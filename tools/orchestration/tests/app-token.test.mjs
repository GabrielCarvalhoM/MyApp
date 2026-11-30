import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, verify } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  MANIFEST_PATH, agentEnv, allowedPermissions, appJwt, cacheFile, clearCache, decodeKey, gitIdentityEnv, isBoardCall, loadAppConfig,
  mintToken, permissionViolations, readCache, readPrivateKey, writeCache,
} from '../lib/app-token.mjs';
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
  const t = await mintToken({ cfg, key: privateKey, fetchImpl: reply(201, { token: FAKE, expires_at: expires, permissions: { contents: 'write', metadata: 'read' } }) });
  assert.equal(req.url, 'https://api.github.com/app/installations/456/access_tokens');
  assert.equal(req.init.method, 'POST');
  assert.match(req.init.headers.Authorization, /^Bearer [\w-]+\.[\w-]+\.[\w-]+$/);
  assert.deepEqual(JSON.parse(req.init.body), { repositories: ['MyApp'], permissions: allowedPermissions() });
  assert.deepEqual([t.token, t.expiresAt, t.installationId], [FAKE, Date.parse(expires), '456']);
  await assert.rejects(mintToken({ cfg, key: privateKey, fetchImpl: reply(201, { token: FAKE, expires_at: expires, permissions: { administration: 'write' } }) }),
    (e) => /administration:write/.test(e.message) && !e.message.includes(FAKE));
  await assert.rejects(mintToken({ cfg, key: privateKey, fetchImpl: reply(401, { message: 'A JSON web token could not be decoded' }) }), /HTTP 401/);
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

test('routing: off by default; gh gets GH_TOKEN in the environment; board calls keep the current login; git gets the app helper', () => {
  assert.equal(agentEnv('gh', ['issue', 'list'], {}), undefined);
  assert.equal(agentEnv('git', ['push'], { PATH: '/bin' }), undefined);
  const env = { REPMILE_AGENT_IDENTITY: 'app', PATH: '/bin', GH_TOKEN: 'founder-token' };
  const token = () => FAKE;
  assert.equal(agentEnv('gh', ['pr', 'create', '--fill'], env, { token }).GH_TOKEN, FAKE);
  assert.equal(agentEnv('/opt/homebrew/bin/gh', ['api', 'repos/x/issues/1/comments'], env, { token }).GH_TOKEN, FAKE);
  for (const args of [['project', 'item-edit', '--id', 'x'], ['api', 'graphql', '-f', 'query=query{user(login:"a"){projectV2(number:1){id}}}']]) {
    assert.equal(isBoardCall(args), true);
    const e = agentEnv('gh', args, env, { token: () => assert.fail('board calls must not mint a token') });
    assert.equal(e.GH_TOKEN, undefined);
    assert.equal(e.PATH, '/bin');
  }
  const g = agentEnv('git', ['push', 'origin', 'x'], env, { cfg: { ...cfg, botUserId: null } });
  assert.equal(g.GIT_CONFIG_KEY_0, 'credential.https://github.com.helper');
  assert.equal(g.GIT_CONFIG_VALUE_0, '');
  assert.match(g.GIT_CONFIG_VALUE_1, /app-token\.mjs" git-credential$/);
  assert.equal(g.GIT_AUTHOR_NAME, undefined); // no bot id yet: commit identity unchanged
  assert.equal(agentEnv('node', ['x'], env), undefined);
  const a = gitIdentityEnv({ ...cfg, botUserId: 900001 }, { GIT_CONFIG_COUNT: '2' });
  assert.equal(a.GIT_CONFIG_COUNT, '6');
  assert.equal(a.GIT_CONFIG_KEY_2, 'credential.https://github.com.helper');
  assert.equal(a.GIT_AUTHOR_EMAIL, '900001+repmile-agents[bot]@users.noreply.github.com');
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
  const board = shim(['project', 'list', '--owner', 'x'], { REPMILE_AGENT_IDENTITY: 'app', GH_TOKEN: 'leaked' });
  assert.match(board.stdout, /token=none/);
});
