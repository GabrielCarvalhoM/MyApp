#!/usr/bin/env node
// The agents' own GitHub identity (#29, Founder decision: option B, a GitHub App). docs/engineering/GITHUB_APP_SETUP.md.
//
// Opt-in: nothing changes unless REPMILE_AGENT_IDENTITY=app. Then `gh` gets an installation token in GH_TOKEN (environment, never
// argv) and `git push` gets it from a credential helper (this file), so the agents act as `<slug>[bot]`, not as the Founder.
//
//   app-token.mjs status                  app, installation, key source, token expiry and permissions (never the token)
//   app-token.mjs refresh                 mint and cache a token (prints nothing)
//   app-token.mjs shell-env               `export` lines for a session (git credential helper, bot commit author); no secret
//   app-token.mjs rollback-env            the lines that undo shell-env and the shim on PATH in the current shell (today's credentials)
//   app-token.mjs exec -- <cmd> [args…]   run one command as the app
//   app-token.mjs git-credential get      git credential helper protocol (stdin/stdout to git only)
//
// Rules:
// - The private key lives outside the repository: macOS Keychain (default) or a file under ~/.config/repmile/ named by
//   REPMILE_GH_APP_KEY_PATH, owned by the user and not readable by group/others.
// - The token is cached in memory or in a 0600 file inside a 0700 per-user directory, and is reused only while at least 10 minutes
//   of its 60-minute life remain. It is never printed, logged, put in argv or in a URL.
// - The token is requested for this repository only, with the manifest's permissions; a token granted anything beyond them
//   (administration, workflows, organization…) is refused and never cached.
// - Board calls (Projects v2) run with the board credential only by explicit caller intent (run(..., { identity: 'board' }) from
//   lib/board.mjs) and only for the allow-listed operations of lib/board-docs.mjs; anything else is refused, never re-routed.
//   GitHub gives installation tokens no access to user-owned projects, so the board credential is chosen by the Founder
//   (app.json `boardCredential`: "pat" = a classic PAT with only the `project` scope, in the Keychain; "app" = the board moved to an
//   organization). Unset: board calls are refused in app mode. There is no fallback to the Founder's `gh` login.
import { createHash, createPrivateKey, sign } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { accessSync, chmodSync, constants, lstatSync, mkdirSync, readFileSync, realpathSync, renameSync, unlinkSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, isAbsolute, join, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { boardOperationError } from './board-docs.mjs';

export const MODE_ENV = 'REPMILE_AGENT_IDENTITY';
export const KEY_PATH_ENV = 'REPMILE_GH_APP_KEY_PATH';
const SELF = fileURLToPath(import.meta.url);
export const APP_CONFIG_PATH = fileURLToPath(new URL('../github-app/app.json', import.meta.url));
export const MANIFEST_PATH = fileURLToPath(new URL('../github-app/manifest.json', import.meta.url));
export const MARGIN_MS = 10 * 60_000;
const API = 'https://api.github.com';
const LEVEL = { read: 1, write: 2, admin: 3 };
const TOKEN_ENVS = ['GH_TOKEN', 'GITHUB_TOKEN', 'GH_ENTERPRISE_TOKEN', 'GITHUB_ENTERPRISE_TOKEN'];

export const appMode = (env = process.env) => env[MODE_ENV] === 'app';

export function loadAppConfig(env = process.env, path = APP_CONFIG_PATH) {
  const c = JSON.parse(readFileSync(path, 'utf8'));
  const pick = (k, e) => env[e] || c[k] || null;
  // The identity (slug, bot) comes from the file only; the environment may point token minting at an installation, nothing more.
  return { ...c, botLogin: c.slug ? `${c.slug}[bot]` : null, appId: pick('appId', 'REPMILE_GH_APP_ID'),
    clientId: pick('clientId', 'REPMILE_GH_APP_CLIENT_ID'), installationId: pick('installationId', 'REPMILE_GH_APP_INSTALLATION_ID') };
}

export const allowedPermissions = (path = MANIFEST_PATH) => JSON.parse(readFileSync(path, 'utf8')).default_permissions;

// Every granted permission must be in the manifest at the same or a lower level.
export function permissionViolations(granted = {}, allowed = allowedPermissions()) {
  return Object.entries(granted).filter(([k, v]) => !allowed[k] || (LEVEL[v] ?? 9) > LEVEL[allowed[k]]).map(([k, v]) => `${k}:${v}`);
}

// ---- JWT (RS256, node crypto) --------------------------------------------------------------------------------------
const b64url = (b) => Buffer.from(b).toString('base64url');
export function appJwt({ iss, key, now = Date.now() }) {
  if (!iss) throw new Error('app sem clientId/appId configurado (github-app/app.json)');
  const t = Math.floor(now / 1000);
  // iat 60 s in the past absorbs clock drift; exp within GitHub's 10-minute maximum.
  const data = `${b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${b64url(JSON.stringify({ iat: t - 60, exp: t + 540, iss: String(iss) }))}`;
  return `${data}.${b64url(sign('sha256', Buffer.from(data), key))}`;
}

// ---- private key ---------------------------------------------------------------------------------------------------
export const keyDir = (home = homedir()) => join(home, '.config', 'repmile');

// Keychain items hold the PEM base64-encoded (one line, so `security -w` never hex-encodes it). Errors never echo the secret.
export function decodeKey(raw = '') {
  const s = raw.trim();
  const pem = s.startsWith('-----BEGIN') ? s : Buffer.from(s, 'base64').toString('utf8').trim();
  if (!pem.startsWith('-----BEGIN')) throw new Error('a chave guardada não é um PEM (nem PEM em base64)');
  const key = createPrivateKey(pem);
  if (key.asymmetricKeyType !== 'rsa') throw new Error('a chave do app precisa ser RSA');
  return key;
}

export function readPrivateKey({ env = process.env, home = homedir(), platform = process.platform, cfg = loadAppConfig(env),
  security = (args) => spawnSync('/usr/bin/security', args, { encoding: 'utf8' }) } = {}) {
  const path = env[KEY_PATH_ENV];
  if (path) {
    const real = realpathSync(resolve(path));
    let dir; try { dir = realpathSync(keyDir(home)); } catch { dir = null; }
    if (!dir || !real.startsWith(dir + sep)) throw new Error(`${KEY_PATH_ENV} precisa apontar para um arquivo dentro de ${keyDir(home)}`);
    const st = lstatSync(real);
    if (!st.isFile()) throw new Error(`${KEY_PATH_ENV} não é um arquivo`);
    if (st.mode & 0o077) throw new Error(`a chave está legível por outros usuários; rode: chmod 600 ${real}`);
    if (typeof process.getuid === 'function' && st.uid !== process.getuid()) throw new Error('a chave pertence a outro usuário');
    return decodeKey(readFileSync(real, 'utf8'));
  }
  if (platform !== 'darwin') throw new Error(`sem chave: defina ${KEY_PATH_ENV} (arquivo em ${keyDir(home)})`);
  const r = security(['find-generic-password', '-s', cfg.keychainService, '-a', cfg.keychainAccount, '-w']);
  if (r.error || r.status !== 0) throw new Error(`chave não encontrada no Keychain (serviço ${cfg.keychainService}); veja GITHUB_APP_SETUP.md`);
  return decodeKey(r.stdout);
}

// ---- token cache ---------------------------------------------------------------------------------------------------
const uid = () => (typeof process.getuid === 'function' ? process.getuid() : 0);
export const cacheFile = (env = process.env) => join(env.TMPDIR || tmpdir(), `repmile-app-token-${uid()}`, 'token.json');
let memo = null;

function privateEntry(p, kind) {
  const st = lstatSync(p);
  const ok = (kind === 'dir' ? st.isDirectory() : st.isFile()) && !st.isSymbolicLink() && st.uid === uid() && !(st.mode & 0o077);
  if (!ok) throw new Error(`cache de token inseguro (${p}); apague-o`);
}

export function readCache({ file = cacheFile(), installationId, now = Date.now() } = {}) {
  if (memo && memo.installationId === String(installationId) && memo.expiresAt - now > MARGIN_MS) return memo;
  try {
    privateEntry(dirname(file), 'dir'); privateEntry(file, 'file');
    const c = JSON.parse(readFileSync(file, 'utf8'));
    if (c.installationId === String(installationId) && c.expiresAt - now > MARGIN_MS && typeof c.token === 'string') return (memo = c);
  } catch (e) { if (/inseguro/.test(e.message)) throw e; }
  return null;
}

export function writeCache(entry, file = cacheFile()) {
  const dir = dirname(file);
  try { mkdirSync(dir, { mode: 0o700 }); } catch (e) { if (e.code !== 'EEXIST') throw e; }
  privateEntry(dir, 'dir');
  const tmp = `${file}.${process.pid}`;
  writeFileSync(tmp, JSON.stringify(entry), { mode: 0o600, flag: 'wx' });
  chmodSync(tmp, 0o600);
  renameSync(tmp, file);
  memo = entry;
}

export function clearCache(file = cacheFile()) { memo = null; try { unlinkSync(file); } catch { /* none */ } }

// ---- installation token ----------------------------------------------------------------------------------------------
export async function mintToken({ cfg = loadAppConfig(), key, allowed = allowedPermissions(), fetchImpl = fetch, now = Date.now() } = {}) {
  if (!cfg.installationId) throw new Error('installationId não configurado (github-app/app.json ou REPMILE_GH_APP_INSTALLATION_ID)');
  const jwt = appJwt({ iss: cfg.clientId || cfg.appId, key: key ?? readPrivateKey({ cfg }), now });
  const res = await fetchImpl(`${API}/app/installations/${encodeURIComponent(cfg.installationId)}/access_tokens`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${jwt}`, Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28', 'User-Agent': 'repmile-orchestration' },
    // Down-scoped on request: this repository only, never more than the manifest.
    body: JSON.stringify({ repositories: [cfg.repository], permissions: allowed }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`GitHub recusou o token de instalação (HTTP ${res.status}${body.message ? `: ${String(body.message).slice(0, 120)}` : ''})`);
  const extra = permissionViolations(body.permissions, allowed);
  if (extra.length) throw new Error(`o token veio com permissões além do manifest (${extra.join(', ')}); corrija a instalação do app`);
  if (typeof body.token !== 'string' || !body.expires_at) throw new Error('resposta do GitHub sem token');
  // GitHub Free enforces rulesets and code-owner review only on public repositories: a private repository means the protections
  // this identity relies on may not be enforced, so the app identity stops (merges stay with the Founder). GITHUB_APP_SETUP.md §6.
  const repos = Array.isArray(body.repositories) ? body.repositories : [];
  if (!repos.length || repos.some((r) => r.private !== false)) throw new Error('o repositório não é público (ou a resposta não diz): no GitHub Free as proteções podem não valer; identidade do app suspensa');
  return { token: body.token, expiresAt: Date.parse(body.expires_at), installationId: String(cfg.installationId), permissions: body.permissions };
}

export async function getToken(opts = {}) {
  const cfg = opts.cfg ?? loadAppConfig();
  const hit = readCache({ installationId: cfg.installationId, file: opts.file });
  if (hit) return hit;
  const t = await mintToken({ ...opts, cfg });
  writeCache(t, opts.file);
  return t;
}

// Synchronous callers (lib/sh.mjs) refresh in a child process that writes the cache; the token never crosses a pipe or argv.
export function getTokenSync(env = process.env) {
  const cfg = loadAppConfig(env);
  let hit = readCache({ installationId: cfg.installationId, file: cacheFile(env) });
  if (hit) return hit.token;
  const r = spawnSync(process.execPath, [SELF, 'refresh'], { env, encoding: 'utf8', stdio: ['ignore', 'ignore', 'pipe'] });
  if (r.status !== 0) throw new Error(`identidade do app indisponível: ${(r.stderr || '').trim().split('\n').pop()}`);
  hit = readCache({ installationId: cfg.installationId, file: cacheFile(env) });
  if (!hit) throw new Error('identidade do app indisponível: cache vazio após refresh');
  return hit.token;
}

// ---- board credential ------------------------------------------------------------------------------------------------
export const BOARD_KEYCHAIN = { service: 'repmile-board-token', account: 'project-pat' };

// Scopes of a classic token, from the X-OAuth-Scopes response header (absent for app and fine-grained tokens).
export function parseScopes(headers = '') {
  const m = /^x-oauth-scopes:[ \t]*(.*)$/im.exec(headers);
  return m ? m[1].split(',').map((s) => s.trim()).filter(Boolean) : null;
}
export const patScopesOk = (scopes) => Array.isArray(scopes) && scopes.includes('project') && scopes.every((s) => s === 'project' || s === 'read:project');

// One read-only call (GET /rate_limit) with the token in the child's environment; returns the token's scopes.
export function liveScopes(token, env = process.env) {
  const r = spawnSync(findRealGh(env), ['api', '-i', 'rate_limit'], { encoding: 'utf8', env: { ...withoutTokens(env), GH_TOKEN: token } });
  if (r.error || r.status !== 0) throw new Error('não consegui conferir os escopos do PAT do quadro (GitHub indisponível?)');
  return parseScopes(r.stdout);
}

let patChecked = null; // sha256 of the PAT whose scopes this process already checked
export const resetPatCheck = () => { patChecked = null; };

export function boardToken({ cfg = loadAppConfig(), env = process.env, platform = process.platform, appToken = () => getTokenSync(env),
  security = (args) => spawnSync('/usr/bin/security', args, { encoding: 'utf8' }), scopes = (t) => liveScopes(t, env) } = {}) {
  if (cfg.boardCredential === 'app') return appToken();
  if (cfg.boardCredential !== 'pat') throw new Error('quadro sem credencial no modo app: o fundador escolhe a opção (GITHUB_APP_SETUP.md §0) e `boardCredential` em app.json; nunca o login do gh');
  if (platform !== 'darwin') throw new Error('o PAT do quadro fica no Keychain do macOS');
  const r = security(['find-generic-password', '-s', BOARD_KEYCHAIN.service, '-a', BOARD_KEYCHAIN.account, '-w']);
  if (r.error || r.status !== 0 || !r.stdout.trim()) throw new Error(`PAT do quadro não encontrado no Keychain (serviço ${BOARD_KEYCHAIN.service})`);
  const token = r.stdout.trim();
  // Once per process: the PAT must carry exactly `project` (a token with `repo`/`workflow` is refused, never used).
  const id = createHash('sha256').update(token).digest('hex');
  if (patChecked !== id) {
    if (!patScopesOk(scopes(token))) throw new Error('PAT do quadro com escopo além de `project` (ou sem escopos): recusado; gere outro só com `project` (GITHUB_APP_SETUP.md §5)');
    patChecked = id;
  }
  return token;
}

// ---- routing -------------------------------------------------------------------------------------------------------
export const SHIM_DIR = fileURLToPath(new URL('../github-app/bin', import.meta.url));

// The real `gh` on PATH, skipping the app shim (github-app/bin): a board call must not pass through the shim, which would replace
// the board credential with the app token.
export function findRealGh(env = process.env) {
  // Compare the resolved executables, so a symlink to the shim (anywhere) is skipped too; relative PATH entries are ignored.
  let shim; try { shim = realpathSync(join(SHIM_DIR, 'gh')); } catch { shim = join(SHIM_DIR, 'gh'); }
  for (const d of (env.PATH ?? '').split(':').filter((x) => isAbsolute(x))) {
    const p = join(d, 'gh');
    try { accessSync(p, constants.X_OK); if (realpathSync(p) !== shim) return p; } catch { /* not here */ }
  }
  throw new Error('o gh real não está no PATH');
}

// The executable run() spawns: board calls go straight to the real gh; everything else as given.
export const resolveBin = (cmd, { identity } = {}, env = process.env) => (identity === 'board' && cmd === 'gh' ? findRealGh(env) : cmd);

const withoutTokens = (env) => Object.fromEntries(Object.entries(env).filter(([k]) => !TOKEN_ENVS.includes(k)));

// Non-secret git configuration for the app identity: only this helper answers for github.com (the empty value resets the helper
// list, so neither osxkeychain nor `gh auth git-credential` hands git the Founder's credentials), SSH remotes are pushed over HTTPS,
// and commits are authored by the bot, never by the Founder's name.
export function gitIdentityEnv(cfg = loadAppConfig(), env = process.env) {
  const out = {};
  const base = Number(env.GIT_CONFIG_COUNT) || 0;
  const entries = [['credential.https://github.com.helper', ''], ['credential.https://github.com.helper', `!"${process.execPath}" "${SELF}" git-credential`],
    ['url.https://github.com/.pushInsteadOf', 'git@github.com:'], ['url.https://github.com/.pushInsteadOf', 'ssh://git@github.com/']];
  entries.forEach(([k, v], i) => { out[`GIT_CONFIG_KEY_${base + i}`] = k; out[`GIT_CONFIG_VALUE_${base + i}`] = v; });
  out.GIT_CONFIG_COUNT = String(base + entries.length);
  if (cfg.botLogin && cfg.botUserId) {
    const email = `${cfg.botUserId}+${cfg.botLogin}@users.noreply.github.com`;
    Object.assign(out, { GIT_AUTHOR_NAME: cfg.botLogin, GIT_AUTHOR_EMAIL: email, GIT_COMMITTER_NAME: cfg.botLogin, GIT_COMMITTER_EMAIL: email });
  }
  return out;
}

// The environment a `gh` / `git` child gets. undefined = inherit (today's behaviour). The board credential is used only when the
// caller says so (identity 'board') AND the operation is allow-listed; argv contents never select a credential.
export function agentEnv(cmd, args, env = process.env, { identity, input, token = () => getTokenSync(env), board, cfg } = {}) {
  if (!appMode(env)) return undefined;
  const name = cmd.split('/').pop();
  if (name === 'gh') {
    if (identity !== 'board') return { ...withoutTokens(env), GH_TOKEN: token() };
    const err = boardOperationError(args, input);
    if (err) throw new Error(`recusado com a credencial do quadro: ${err}`);
    return { ...withoutTokens(env), GH_TOKEN: (board ?? (() => boardToken({ cfg: cfg ?? loadAppConfig(env), env })))() };
  }
  if (identity === 'board') throw new Error(`a credencial do quadro só serve ao gh, não a ${name}`);
  if (name === 'git') return { ...env, ...gitIdentityEnv(cfg ?? loadAppConfig(env), env) };
  return undefined;
}

// ---- CLI -----------------------------------------------------------------------------------------------------------
const shq = (s) => `'${String(s).replace(/'/g, `'\\''`)}'`;

async function main(argv) {
  const [cmd, ...rest] = argv;
  if (cmd === 'refresh') { await getToken(); return 0; }
  if (cmd === 'status') {
    const cfg = loadAppConfig();
    const t = await getToken({ cfg });
    console.log(`app ${cfg.slug} (id ${cfg.appId ?? '?'}) · instalação ${cfg.installationId} · bot ${cfg.botLogin}`);
    console.log(`chave: ${process.env[KEY_PATH_ENV] ? 'arquivo' : 'Keychain'} · token válido até ${new Date(t.expiresAt).toISOString()} (renova 10 min antes)`);
    console.log(`permissões: ${Object.entries(t.permissions ?? {}).map(([k, v]) => `${k}:${v}`).join(', ')}`);
    return 0;
  }
  if (cmd === 'shell-env') {
    const env = { [MODE_ENV]: 'app', ...gitIdentityEnv(loadAppConfig(), {}) };
    for (const [k, v] of Object.entries(env)) console.log(`export ${k}=${shq(v)}`);
    return 0;
  }
  if (cmd === 'rollback-env') {
    clearCache(); // the cached app token goes too
    const shim = SHIM_DIR;
    const path = (process.env.PATH ?? '').split(':').filter((d) => d && d !== shim && (() => { try { return realpathSync(d) !== realpathSync(shim); } catch { return true; } })());
    const vars = [MODE_ENV, 'GH_TOKEN', 'GIT_AUTHOR_NAME', 'GIT_AUTHOR_EMAIL', 'GIT_COMMITTER_NAME', 'GIT_COMMITTER_EMAIL', 'GIT_CONFIG_COUNT',
      ...Object.keys(process.env).filter((k) => /^GIT_CONFIG_(KEY|VALUE)_\d+$/.test(k))];
    console.log(`unset ${vars.join(' ')}`);
    console.log(`export PATH=${shq(path.join(':'))}`);
    return 0;
  }
  if (cmd === 'git-credential') {
    if (rest[0] === 'erase') { clearCache(); return 0; } // git rejected the token: mint a fresh one next time
    if (rest[0] !== 'get') return 0; // store: nothing is persisted by git
    const input = Object.fromEntries(readFileSync(0, 'utf8').split('\n').filter((l) => l.includes('=')).map((l) => [l.slice(0, l.indexOf('=')), l.slice(l.indexOf('=') + 1)]));
    if (input.protocol !== 'https' || input.host !== 'github.com') return 0;
    const t = await getToken();
    process.stdout.write(`username=x-access-token\npassword=${t.token}\n`);
    return 0;
  }
  if (cmd === 'exec') {
    const [bin, ...args] = rest[0] === '--' ? rest.slice(1) : rest;
    if (!bin) throw new Error('uso: app-token.mjs exec -- <comando> [args…]');
    const env = { ...process.env, [MODE_ENV]: 'app' };
    const childEnv = agentEnv(bin, args, env) ?? { ...env, GH_TOKEN: (await getToken()).token, ...gitIdentityEnv(loadAppConfig(env), env) };
    const r = spawnSync(bin, args, { stdio: 'inherit', env: childEnv });
    return r.status ?? 1;
  }
  console.error('uso: app-token.mjs <status|refresh|shell-env|rollback-env|exec|git-credential>');
  return 2;
}

const isMain = () => { try { return realpathSync(process.argv[1]) === realpathSync(SELF); } catch { return false; } };
if (isMain()) {
  main(process.argv.slice(2)).then((code) => { process.exitCode = code; }, (e) => { console.error(`app-token: ${e.message}`); process.exitCode = 2; });
}
