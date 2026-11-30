import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, verify } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { request as httpRequest } from 'node:http';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, statSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  BOARD_KEYCHAIN, MANIFEST_PATH, agentEnv, allowedPermissions, appJwt, boardToken, cacheFile, clearCache, decodeKey, findRealGh, gitIdentityEnv,
  loadAppConfig, mintToken, parseScopes, permissionViolations, readCache, readPrivateKey, resetPatCheck, resolveBin, writeCache,
} from '../lib/app-token.mjs';
import { BOARD_DOCUMENTS, ISSUE_ITEMS_QUERY, ITEMS_QUERY, UPDATE_FIELD_OPTIONS, boardOperationError } from '../lib/board-docs.mjs';
import { ISSUE_Q, readIssue } from '../lib/board.mjs';
import { registerServer } from '../github-app/register.mjs';
import { run } from '../lib/sh.mjs';

const TOOL = fileURLToPath(new URL('../lib/app-token.mjs', import.meta.url));
const SHIM = fileURLToPath(new URL('../github-app/bin/gh', import.meta.url));
const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const PEM = privateKey.export({ type: 'pkcs1', format: 'pem' });
const FAKE = 'ghs_FAKEtoken0000000000000000000000000000';
const tmp = () => mkdtempSync(join(tmpdir(), 'repmile-app-test-'));
const cfg = { ...loadAppConfig({}), appId: '123', clientId: 'Iv1.test', installationId: '456' };

test('manifest: least privilege — no administration, workflows, organization or account permissions, no OAuth, no webhooks', () => {
  const m = JSON.parse(readFileSync(MANIFEST_PATH, 'utf8'));
  assert.deepEqual(m.default_permissions, { metadata: 'read', contents: 'write', pull_requests: 'write', issues: 'write', checks: 'read', actions: 'read' });
  for (const k of Object.keys(m.default_permissions)) assert.doesNotMatch(k, /^(administration|workflows|organization_|members|secrets|environments)/);
  assert.equal(m.public, false);
  assert.equal(m.request_oauth_on_install, false);
  assert.deepEqual(m.default_events, []);
  assert.equal(m.callback_urls, undefined);
});

test('JWT: RS256 signed with node crypto, iat 60 s back, exp inside the 10-minute limit, iss = client id', () => {
  const now = Date.UTC(2026, 10, 30, 12, 0, 0);
  const jwt = appJwt({ iss: 'Iv1.test', key: privateKey, now });
  const [h, p, s] = jwt.split('.');
  assert.deepEqual(JSON.parse(Buffer.from(h, 'base64url')), { alg: 'RS256', typ: 'JWT' });
  const payload = JSON.parse(Buffer.from(p, 'base64url'));
  assert.equal(payload.iss, 'Iv1.test');
  assert.equal(payload.iat, now / 1000 - 60);
  assert.ok(payload.exp - now / 1000 <= 600 && payload.exp > now / 1000);
  assert.ok(verify('sha256', Buffer.from(`${h}.${p}`), publicKey, Buffer.from(s, 'base64url')));
  assert.throws(() => appJwt({ iss: null, key: privateKey }), /clientId\/appId/);
});

test('private key: PEM or base64 PEM; anything else is refused without echoing the secret', () => {
  assert.equal(decodeKey(PEM).asymmetricKeyType, 'rsa');
  assert.equal(decodeKey(Buffer.from(PEM).toString('base64')).asymmetricKeyType, 'rsa');
  const secret = 'not-a-key-SECRET-VALUE';
  assert.throws(() => decodeKey(secret), (e) => !e.message.includes(secret));
  const ec = generateKeyPairSync('ec', { namedCurve: 'P-256' }).privateKey.export({ type: 'pkcs8', format: 'pem' });
  assert.throws(() => decodeKey(ec), /RSA/);
});

test('private key file: only inside ~/.config/repmile, owned by the user, mode 0600', () => {
  const home = tmp();
  const dir = join(home, '.config', 'repmile');
  mkdirSync(dir, { recursive: true });
  const inside = join(dir, 'app.pem');
  writeFileSync(inside, PEM, { mode: 0o600 });
  assert.equal(readPrivateKey({ env: { REPMILE_GH_APP_KEY_PATH: inside }, home, cfg }).asymmetricKeyType, 'rsa');
  chmodSync(inside, 0o644);
  assert.throws(() => readPrivateKey({ env: { REPMILE_GH_APP_KEY_PATH: inside }, home, cfg }), /chmod 600/);
  const outside = join(home, 'app.pem');
  writeFileSync(outside, PEM, { mode: 0o600 });
  assert.throws(() => readPrivateKey({ env: { REPMILE_GH_APP_KEY_PATH: outside }, home, cfg }), /dentro de/);
});

test('private key from the Keychain (default on macOS): base64 item read through `security`, absent item is a clear error', () => {
  let asked;
  const ok = (args) => { asked = args; return { status: 0, stdout: `${Buffer.from(PEM).toString('base64')}\n` }; };
  assert.equal(readPrivateKey({ env: {}, platform: 'darwin', cfg, security: ok }).asymmetricKeyType, 'rsa');
  assert.deepEqual(asked, ['find-generic-password', '-s', 'repmile-github-app', '-a', 'private-key', '-w']);
  assert.throws(() => readPrivateKey({ env: {}, platform: 'darwin', cfg, security: () => ({ status: 44, stdout: '' }) }), /Keychain/);
  assert.throws(() => readPrivateKey({ env: {}, platform: 'linux', cfg }), /REPMILE_GH_APP_KEY_PATH/);
});

test('granted permissions above the manifest are violations (administration, workflows, a write where read was asked)', () => {
  const allowed = allowedPermissions();
  assert.deepEqual(permissionViolations({ contents: 'write', issues: 'write', metadata: 'read' }, allowed), []);
  assert.deepEqual(permissionViolations({ administration: 'write', workflows: 'write', checks: 'write', members: 'read' }, allowed),
    ['administration:write', 'workflows:write', 'checks:write', 'members:read']);
});

test('installation token: JWT in the header only, this repository only, manifest permissions; over-privileged tokens refused', async () => {
  let req;
  const reply = (status, body) => async (url, init) => { req = { url, init }; return { ok: status < 300, status, json: async () => body }; };
  const expires = '2026-11-30T13:00:00Z';
  const t = await mintToken({ cfg, key: privateKey, fetchImpl: reply(201, { token: FAKE, expires_at: expires, permissions: { contents: 'write', metadata: 'read' }, repositories: [{ full_name: 'GabrielCarvalhoM/MyApp', private: false }] }) });
  assert.equal(req.url, 'https://api.github.com/app/installations/456/access_tokens');
  assert.equal(req.init.method, 'POST');
  assert.match(req.init.headers.Authorization, /^Bearer [\w-]+\.[\w-]+\.[\w-]+$/);
  assert.deepEqual(JSON.parse(req.init.body), { repositories: ['MyApp'], permissions: allowedPermissions() });
  assert.deepEqual([t.token, t.expiresAt, t.installationId], [FAKE, Date.parse(expires), '456']);
  await assert.rejects(mintToken({ cfg, key: privateKey, fetchImpl: reply(201, { token: FAKE, expires_at: expires, permissions: { administration: 'write' } }) }),
    (e) => /administration:write/.test(e.message) && !e.message.includes(FAKE));
  await assert.rejects(mintToken({ cfg, key: privateKey, fetchImpl: reply(401, { message: 'A JSON web token could not be decoded' }) }), /HTTP 401/);
  // GitHub Free: protections are enforced only on public repositories. Private (or unknown) → the app identity stops.
  for (const repositories of [[{ private: true }], [], undefined, [{ full_name: 'x' }]]) {
    await assert.rejects(mintToken({ cfg, key: privateKey, fetchImpl: reply(201, { token: FAKE, expires_at: expires, permissions: {}, repositories }) }),
      (e) => /não é público/.test(e.message) && !e.message.includes(FAKE));
  }
  await assert.rejects(mintToken({ cfg: { ...cfg, installationId: null }, key: privateKey }), /installationId/);
});

test('token cache: 0600 file in a 0700 directory; reused only with more than 10 minutes left; insecure cache refused', () => {
  const file = join(tmp(), 'cache', 'token.json');
  const now = Date.now();
  writeCache({ token: FAKE, expiresAt: now + 60 * 60_000, installationId: '456' }, file);
  assert.equal(statSync(file).mode & 0o777, 0o600);
  assert.equal(statSync(join(file, '..')).mode & 0o777, 0o700);
  clearCache('/nonexistent'); // drop the in-memory copy, keep the file
  assert.equal(readCache({ file, installationId: '456', now })?.token, FAKE);
  clearCache('/nonexistent');
  assert.equal(readCache({ file, installationId: '456', now: now + 51 * 60_000 }), null);
  assert.equal(readCache({ file, installationId: '999', now }), null);
  chmodSync(join(file, '..'), 0o755);
  clearCache('/nonexistent');
  assert.throws(() => readCache({ file, installationId: '456', now }), /inseguro/);
});

test('routing: off by default; every gh call gets the app token, whatever argv says; git gets the app helper', () => {
  assert.equal(agentEnv('gh', ['issue', 'list'], {}), undefined);
  assert.equal(agentEnv('gh', ['project', 'list'], {}, { identity: 'board' }), undefined); // no flag: today's login, board or not
  assert.equal(agentEnv('git', ['push'], { PATH: '/bin' }), undefined);
  const env = { REPMILE_AGENT_IDENTITY: 'app', PATH: '/bin', GH_TOKEN: 'founder-token', GITHUB_TOKEN: 'x' };
  const token = () => FAKE;
  const board = () => assert.fail('the board credential needs explicit board intent');
  assert.equal(agentEnv('gh', ['pr', 'create', '--fill'], env, { token, board }).GH_TOKEN, FAKE);
  assert.equal(agentEnv('/opt/homebrew/bin/gh', ['api', 'repos/x/issues/1/comments'], env, { token, board }).GITHUB_TOKEN, undefined);
  // P1-1: argv that mentions projects never selects the board credential.
  for (const args of [['project', 'item-edit', '--id', 'x'], ['api', 'graphql', '-f', 'query=query{user(login:"a"){projectV2(number:1){id}}}']]) {
    assert.equal(agentEnv('gh', args, env, { token, board }).GH_TOKEN, FAKE);
  }
  const g = agentEnv('git', ['push', 'origin', 'x'], env, { cfg: { ...cfg, botUserId: null } });
  assert.equal(g.GIT_CONFIG_KEY_0, 'credential.https://github.com.helper');
  assert.equal(g.GIT_CONFIG_VALUE_0, '');
  assert.match(g.GIT_CONFIG_VALUE_1, /app-token\.mjs" git-credential$/);
  assert.equal(g.GIT_AUTHOR_NAME, undefined); // no bot id yet: commit identity unchanged
  assert.equal(agentEnv('node', ['x'], env), undefined);
  assert.throws(() => agentEnv('git', ['push'], env, { identity: 'board' }), /só serve ao gh/);
  const a = gitIdentityEnv({ ...cfg, botUserId: 900001 }, { GIT_CONFIG_COUNT: '2' });
  assert.equal(a.GIT_CONFIG_COUNT, '6');
  assert.equal(a.GIT_CONFIG_KEY_2, 'credential.https://github.com.helper');
  assert.equal(a.GIT_AUTHOR_EMAIL, '900001+repmile-agents[bot]@users.noreply.github.com');
});

test('P1-1: the board credential only with explicit intent AND an allow-listed operation; anything else is refused, never re-routed', () => {
  const env = { REPMILE_AGENT_IDENTITY: 'app', PATH: '/bin', GH_TOKEN: 'founder-token' };
  const PAT = 'ghp_FAKEboardPAT000000000000000000000000';
  const o = { identity: 'board', token: () => assert.fail('board calls never use the app token here'), board: () => PAT };
  const body = (query, variables = {}) => JSON.stringify({ query, variables });
  assert.equal(agentEnv('gh', ['project', 'item-edit', '--id', 'x'], env, o).GH_TOKEN, PAT);
  assert.equal(agentEnv('gh', ['api', 'graphql', '--input', '-'], env, { ...o, input: body(ITEMS_QUERY, { owner: 'a', number: 1 }) }).GH_TOKEN, PAT);
  const refused = [
    [['project', 'delete', '1'], undefined],
    [['api', 'graphql', '-f', `query=${ITEMS_QUERY}`], undefined], // documents travel whole on stdin only
    // A mutation that mentions projectV2 (comment, alias, field) is not an allow-listed document.
    [['api', 'graphql', '--input', '-'], body('mutation{addLabelsToLabelable(input:{labelableId:"I",labelIds:["L"]}){clientMutationId}} # projectV2')],
    [['api', 'graphql', '--input', '-'], body(`${UPDATE_FIELD_OPTIONS} mutation x{addComment(input:{subjectId:"I",body:"APROVADO"}){clientMutationId}}`)],
    [['api', 'graphql', '--input', '-'], JSON.stringify({ query: ITEMS_QUERY, variables: {}, operationName: 'x' })],
    [['api', 'graphql', '--input', '-'], 'not json'],
    [['issue', 'edit', '1', '--add-label', 'governance:approved'], undefined],
    [['api', 'repos/x/y/issues/1/labels', '-f', 'labels[]=governance:approved'], undefined],
  ];
  for (const [args, input] of refused) {
    assert.ok(boardOperationError(args, input), args.join(' '));
    assert.throws(() => agentEnv('gh', args, env, { ...o, input }), /recusado com a credencial do quadro/, args.join(' '));
  }
  assert.ok(BOARD_DOCUMENTS.size >= 8);
  for (const d of BOARD_DOCUMENTS) assert.doesNotMatch(d, /addLabels|addComment|removeLabels|updateIssue|addPullRequestReview|merge/i);
});

test('P1-1: board credential — unset means refused (no fallback to the gh login); "pat" reads only the Keychain item', () => {
  assert.throws(() => boardToken({ cfg: { ...cfg, boardCredential: null } }), /nunca o login do gh/);
  let asked;
  const project = () => ['project'];
  resetPatCheck();
  assert.equal(boardToken({ cfg: { ...cfg, boardCredential: 'pat' }, platform: 'darwin', scopes: project, security: (a) => { asked = a; return { status: 0, stdout: 'ghp_x\n' }; } }), 'ghp_x');
  assert.deepEqual(asked, ['find-generic-password', '-s', BOARD_KEYCHAIN.service, '-a', BOARD_KEYCHAIN.account, '-w']);
  assert.throws(() => boardToken({ cfg: { ...cfg, boardCredential: 'pat' }, platform: 'darwin', scopes: project, security: () => ({ status: 44, stdout: '' }) }), /Keychain/);
  assert.equal(boardToken({ cfg: { ...cfg, boardCredential: 'app' }, appToken: () => FAKE }), FAKE);
  const env = { REPMILE_AGENT_IDENTITY: 'app', PATH: '/bin' };
  assert.throws(() => agentEnv('gh', ['project', 'list'], env, { identity: 'board', cfg: { ...cfg, boardCredential: null } }), /nunca o login do gh/);
});

test('the agent identity is read from app.json only (no environment override of slug or bot)', () => {
  assert.equal(loadAppConfig({ REPMILE_GH_APP_SLUG: 'evil' }).botLogin, 'repmile-agents[bot]');
});

test('sh.mjs: git under the flag sees only the app credential helper; without it, today\'s configuration', () => {
  // -z: NUL-terminated values, so an empty helper (the reset) survives run()'s trim even when it is the first entry.
  const helpers = () => run('git', ['config', '-z', '--get-all', 'credential.https://github.com.helper'], { allowFail: true }).out.split('\0').slice(0, -1);
  const before = helpers();
  process.env.REPMILE_AGENT_IDENTITY = 'app';
  try {
    const during = helpers();
    assert.ok(during.at(-1).endsWith('app-token.mjs" git-credential'));
    assert.equal(during.at(-2), '');
  } finally { delete process.env.REPMILE_AGENT_IDENTITY; }
  assert.deepEqual(helpers(), before);
});

const cli = (args, { env = {}, input } = {}) => spawnSync(process.execPath, [TOOL, ...args], { encoding: 'utf8', input, env: { PATH: process.env.PATH, HOME: process.env.HOME, ...env } });

test('CLI: shell-env exports no secret; git-credential answers only github.com over https', () => {
  const r = cli(['shell-env']);
  assert.equal(r.status, 0);
  assert.match(r.stdout, /export REPMILE_AGENT_IDENTITY='app'/);
  assert.doesNotMatch(r.stdout, /gh[sp]_|GH_TOKEN|password/);
  const other = cli(['git-credential', 'get'], { input: 'protocol=https\nhost=gitlab.com\n\n' });
  assert.equal(other.status, 0);
  assert.equal(other.stdout, '');
  assert.equal(cli(['git-credential', 'store'], { input: 'protocol=https\nhost=github.com\n\n' }).stdout, '');
});

test('CLI: git-credential erase drops the cached token (git rejected it)', () => {
  const dir = tmp();
  const env = { TMPDIR: dir, REPMILE_GH_APP_INSTALLATION_ID: '456' };
  writeCache({ token: FAKE, expiresAt: Date.now() + 60 * 60_000, installationId: '456' }, cacheFile(env));
  clearCache('/nonexistent');
  assert.equal(cli(['git-credential', 'erase'], { env, input: 'protocol=https\nhost=github.com\n\n' }).status, 0);
  assert.equal(readCache({ file: cacheFile(env), installationId: '456' }), null);
});

test('CLI: git-credential and the gh shim use the cached token; the token reaches the child only through the environment', () => {
  const dir = tmp();
  const env = { TMPDIR: dir, REPMILE_GH_APP_INSTALLATION_ID: '456' };
  writeCache({ token: FAKE, expiresAt: Date.now() + 60 * 60_000, installationId: '456' }, cacheFile(env));
  clearCache('/nonexistent');
  const cred = cli(['git-credential', 'get'], { env, input: 'protocol=https\nhost=github.com\n\n' });
  assert.equal(cred.stdout, `username=x-access-token\npassword=${FAKE}\n`);
  // A fake `gh` reports what it received.
  const fake = join(dir, 'realbin');
  mkdirSync(fake);
  writeFileSync(join(fake, 'gh'), '#!/bin/sh\necho "args=$*"\necho "token=${GH_TOKEN:-none}"\n', { mode: 0o755 });
  const shim = (args, extra = {}) => spawnSync(SHIM, args, { encoding: 'utf8', env: { PATH: `${join(SHIM, '..')}:${fake}:/usr/bin:/bin:${process.env.PATH}`, ...env, ...extra } });
  const off = shim(['issue', 'list']);
  assert.equal(off.status, 0, off.stderr);
  assert.match(off.stdout, /token=none/);
  const on = shim(['issue', 'list'], { REPMILE_AGENT_IDENTITY: 'app' });
  assert.match(on.stdout, new RegExp(`token=${FAKE}`));
  assert.doesNotMatch(on.stdout.split('\n')[0], /ghs_/); // never in argv
  // The shim never picks the board credential: a project call gets the app token too (and fails on a user board by design).
  const board = shim(['project', 'list', '--owner', 'x'], { REPMILE_AGENT_IDENTITY: 'app', GH_TOKEN: 'founder-token' });
  assert.match(board.stdout, new RegExp(`token=${FAKE}`));
  // Exit codes and signals pass through.
  writeFileSync(join(fake, 'gh'), '#!/bin/sh\nexit 3\n', { mode: 0o755 });
  assert.equal(shim(['x']).status, 3);
  writeFileSync(join(fake, 'gh'), '#!/bin/sh\nkill -TERM $$\n', { mode: 0o755 });
  assert.equal(shim(['x']).signal, 'SIGTERM');
});

// A fake `gh` that reports the token it received and what it was asked.
function fakeGh(dir, script = 'echo "token=${GH_TOKEN:-none}"; echo "args=$*"') {
  const bin = join(dir, 'realbin');
  mkdirSync(bin, { recursive: true });
  writeFileSync(join(bin, 'gh'), `#!/bin/sh\n${script}\n`, { mode: 0o755 });
  return bin;
}

test('P2-A: a board call never passes through the app shim on PATH; it reaches the real gh with the board credential', () => {
  const dir = tmp();
  const env = { TMPDIR: dir, REPMILE_GH_APP_INSTALLATION_ID: '456', REPMILE_AGENT_IDENTITY: 'app', PATH: `${join(SHIM, '..')}:${fakeGh(dir)}:/usr/bin:/bin:${process.env.PATH}` };
  writeCache({ token: FAKE, expiresAt: Date.now() + 3600e3, installationId: '456' }, cacheFile(env));
  clearCache('/nonexistent');
  const input = JSON.stringify({ query: ITEMS_QUERY, variables: {} });
  const childEnv = agentEnv('gh', ['api', 'graphql', '--input', '-'], env, { identity: 'board', input, board: () => 'ghp_BOARDPAT' });
  // What run() spawns for a board call: the real gh, skipping github-app/bin.
  const bin = resolveBin('gh', { identity: 'board' }, env);
  assert.equal(bin, join(dir, 'realbin', 'gh'));
  assert.match(spawnSync(bin, ['api', 'graphql', '--input', '-'], { env: childEnv, input, encoding: 'utf8' }).stdout, /token=ghp_BOARDPAT/);
  // The QRE repro: resolving `gh` through PATH hits the shim, which swaps in the app token. resolveBin avoids exactly that.
  assert.match(spawnSync('gh', ['api', 'graphql', '--input', '-'], { env: childEnv, input, encoding: 'utf8' }).stdout, new RegExp(`token=${FAKE}`));
  assert.equal(resolveBin('gh', {}, env), 'gh');
  assert.throws(() => findRealGh({ PATH: join(SHIM, '..') }), /gh real/);
  // A symlink to the shim elsewhere on PATH is skipped (it would loop); relative PATH entries are ignored.
  const link = join(dir, 'linkbin');
  mkdirSync(link);
  symlinkSync(SHIM, join(link, 'gh'));
  assert.equal(findRealGh({ PATH: `${link}:${join(dir, 'realbin')}` }), join(dir, 'realbin', 'gh'));
  assert.throws(() => findRealGh({ PATH: 'realbin:.' }), /gh real/);
});

test('readIssue after the split: issue and labels through the default identity; project items through the allow-listed board document', () => {
  const dir = tmp();
  const log = join(dir, 'calls.log');
  const issueJson = JSON.stringify({ data: { repository: { issue: { id: 'I_1', number: 29, title: 't', url: 'u', state: 'OPEN', labels: { nodes: [{ name: 'priority:p0' }] } } } } });
  const itemsJson = JSON.stringify({ data: { node: { projectItems: { nodes: [
    { id: 'PVTI_other', project: { id: 'P_other', number: 9 }, fieldValues: { nodes: [] } },
    { id: 'PVTI_1', project: { id: 'P_1', number: 1 }, fieldValues: { nodes: [{ name: 'Ready', field: { name: 'Status' } }, { text: 'link', field: { name: 'Evidências' } }] } }] } } } });
  writeFileSync(join(dir, 'issue.json'), issueJson); writeFileSync(join(dir, 'items.json'), itemsJson);
  const bin = fakeGh(dir, `if [ "$3" = "--input" ]; then echo "board $(cat | head -c 80)" >> ${log}; cat ${dir}/items.json; else echo "default $*" | head -c 120 >> ${log}; echo >> ${log}; cat ${dir}/issue.json; fi`);
  const saved = process.env.PATH;
  process.env.PATH = `${bin}:${saved}`;
  try {
    const i = readIssue({ repo: 'GabrielCarvalhoM/MyApp' }, 29, { projectId: 'P_1' }, dir);
    assert.deepEqual([i.itemId, i.values, i.labels], ['PVTI_1', { Status: 'Ready', 'Evidências': 'link' }, ['priority:p0']]);
  } finally { process.env.PATH = saved; }
  const calls = readFileSync(log, 'utf8').trim().split('\n');
  assert.equal(calls.length, 2);
  assert.match(calls[0], /^default api graphql -f query=query\(\$owner/);
  assert.doesNotMatch(calls[0], /projectItems/);
  assert.match(calls[1], /^board \{"query":"query\(\$id:ID!\)\{node\(id:\$id\)\{\.\.\. on Issue\{projectItems/);
  assert.ok(BOARD_DOCUMENTS.has(ISSUE_ITEMS_QUERY) && !BOARD_DOCUMENTS.has(ISSUE_Q));
});

test('P2-1: the manifest server answers only on Host 127.0.0.1:<port> (421 otherwise) and redirects to 127.0.0.1', async () => {
  const server = registerServer({ cfg, state: 'abc' });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const port = server.address().port;
  const get = (host, path = '/') => new Promise((resolve, reject) => {
    const req = httpRequest({ host: '127.0.0.1', port, path, headers: { Host: host } }, (res) => { let b = ''; res.on('data', (d) => { b += d; }); res.on('end', () => resolve({ status: res.statusCode, body: b })); });
    req.on('error', reject); req.end();
  });
  try {
    for (const h of [`localhost:${port}`, `[::1]:${port}`, 'evil.example', `127.0.0.1:${port + 1}`]) assert.equal((await get(h)).status, 421, h);
    assert.equal((await get(`localhost:${port}`, '/callback?code=x&state=abc')).status, 421);
    const ok = await get(`127.0.0.1:${port}`);
    assert.equal(ok.status, 200);
    assert.match(ok.body, new RegExp(`redirect_url&#34;:&#34;http://127\\.0\\.0\\.1:${port}/callback`));
    assert.match(ok.body, /action="https:\/\/github\.com\/settings\/apps\/new\?state=abc"/);
  } finally { server.close(); }
});

test('rollback: shell-env then rollback-env in the same shell gives back today\'s gh, git helpers and identity', () => {
  const dir = tmp();
  const real = fakeGh(dir);
  const script = [
    `export PATH="${join(SHIM, '..')}:${real}:$PATH"`,
    `eval "$("${process.execPath}" "${TOOL}" shell-env)"`,
    'echo "on mode=$REPMILE_AGENT_IDENTITY gh=$(command -v gh)"; git config --get-all credential.https://github.com.helper | tail -1',
    `eval "$("${process.execPath}" "${TOOL}" rollback-env)"`,
    'echo "off mode=${REPMILE_AGENT_IDENTITY:-none} gh=$(command -v gh) author=${GIT_AUTHOR_NAME:-none} count=${GIT_CONFIG_COUNT:-none}"',
    'git config --get-all credential.https://github.com.helper | grep -c app-token || true',
  ].join('\n');
  const r = spawnSync('/bin/sh', ['-c', script], { encoding: 'utf8', cwd: dir, env: { PATH: process.env.PATH, HOME: process.env.HOME } });
  const lines = r.stdout.trim().split('\n');
  assert.match(lines[0], new RegExp(`on mode=app gh=${join(SHIM, '..')}/gh`));
  assert.match(lines[1], /app-token\.mjs" git-credential$/);
  assert.equal(lines[2], `off mode=none gh=${join(real, 'gh')} author=none count=none`);
  assert.equal(lines[3], '0');
});

test('boardToken: the PAT scopes are checked once per process; anything beyond `project` is refused, never used', () => {
  const pat = (stdout) => ({ cfg: { ...cfg, boardCredential: 'pat' }, platform: 'darwin', security: () => ({ status: 0, stdout }) });
  let calls = 0;
  const project = () => { calls += 1; return ['project']; };
  resetPatCheck();
  assert.equal(boardToken({ ...pat('ghp_A'), scopes: project }), 'ghp_A');
  assert.equal(boardToken({ ...pat('ghp_A'), scopes: project }), 'ghp_A');
  assert.equal(calls, 1); // one live check per process for the same token
  for (const bad of [['project', 'repo'], ['project', 'workflow'], ['read:project'], [], null]) {
    resetPatCheck();
    assert.throws(() => boardToken({ ...pat('ghp_B'), scopes: () => bad }), /escopo além de `project`/, JSON.stringify(bad));
  }
  resetPatCheck();
  assert.throws(() => boardToken({ ...pat('ghp_C'), scopes: () => { throw new Error('não consegui conferir os escopos'); } }), /conferir os escopos/);
  // A new token in the Keychain is checked again.
  resetPatCheck(); calls = 0;
  boardToken({ ...pat('ghp_A'), scopes: project }); boardToken({ ...pat('ghp_D'), scopes: project });
  assert.equal(calls, 2);
  assert.deepEqual(parseScopes('HTTP/2.0 200 OK\r\nX-Oauth-Scopes: project, read:project\r\n'), ['project', 'read:project']);
  assert.equal(boardOperationError(['project', 'item-archive', '1']), null);
  assert.ok(boardOperationError(['project', 'item-delete', '1']));
});

test('rollback-env also drops the cached app token', () => {
  const dir = tmp();
  const env = { TMPDIR: dir, REPMILE_GH_APP_INSTALLATION_ID: '456' };
  writeCache({ token: FAKE, expiresAt: Date.now() + 3600e3, installationId: '456' }, cacheFile(env));
  clearCache('/nonexistent');
  const r = cli(['rollback-env'], { env });
  assert.equal(r.status, 0);
  assert.doesNotMatch(r.stdout, /ghs_/);
  assert.equal(readCache({ file: cacheFile(env), installationId: '456' }), null);
});
