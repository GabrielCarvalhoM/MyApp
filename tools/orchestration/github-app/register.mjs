#!/usr/bin/env node
// Founder-run helper for the agents' GitHub App (#29). docs/engineering/GITHUB_APP_SETUP.md. Agents never run it.
//
//   register.mjs create   GitHub App Manifest flow on http://127.0.0.1: the Founder confirms on github.com, the private key goes
//                         straight into the macOS Keychain (never to disk, stdout or a log); app id / client id go to app.json.
//   register.mjs finish   after installing the app: fills installationId and botUserId in app.json and checks the installation
//                         (this repository only, permissions no wider than the manifest).
//
// Prints identifiers only (app id, client id, installation id, bot id): none is a secret. The client secret and the webhook
// secret returned by GitHub are discarded (the app uses neither OAuth nor webhooks).
import { createServer } from 'node:http';
import { randomBytes } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { readFileSync, realpathSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_CONFIG_PATH, MANIFEST_PATH, allowedPermissions, appJwt, decodeKey, loadAppConfig, mintToken, permissionViolations, readPrivateKey } from '../lib/app-token.mjs';

const API = 'https://api.github.com';
const HEADERS = { Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28', 'User-Agent': 'repmile-orchestration' };
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const saveConfig = (patch) => {
  const c = JSON.parse(readFileSync(APP_CONFIG_PATH, 'utf8'));
  writeFileSync(APP_CONFIG_PATH, `${JSON.stringify({ ...c, ...patch }, null, 2)}\n`);
};

function storeKey(pem, cfg) {
  const b64 = Buffer.from(pem).toString('base64');
  // `security -i` reads the command from stdin, so the key is never in any process's argv.
  const r = spawnSync('/usr/bin/security', ['-i'], { encoding: 'utf8',
    input: `add-generic-password -U -s ${cfg.keychainService} -a ${cfg.keychainAccount} -l repmile-github-app-key -T /usr/bin/security -w ${b64}\n` });
  if (r.status !== 0 || /error/i.test(r.stderr ?? '')) throw new Error('não consegui gravar a chave no Keychain');
  // Read it back: the stored item must decode to the very key GitHub returned.
  const back = readPrivateKey({ env: {}, cfg });
  const want = decodeKey(pem);
  if (back.export({ type: 'pkcs8', format: 'pem' }) !== want.export({ type: 'pkcs8', format: 'pem' })) throw new Error('a chave lida do Keychain difere da recebida');
}

// The local server of the manifest flow (exported for tests; `create` starts it).
export function registerServer({ cfg = loadAppConfig({}), state = randomBytes(16).toString('hex') } = {}) {
  // 127.0.0.1, never `localhost` (macOS may resolve it to ::1 first, where another local process could listen and take the code).
  const server = createServer(async (req, res) => {
    const port = server.address().port;
    const origin = `127.0.0.1:${port}`;
    if (req.headers.host !== origin) { res.writeHead(421); return res.end(); }
    const url = new URL(req.url, `http://${origin}`);
    if (url.pathname === '/') {
      const manifest = { ...JSON.parse(readFileSync(MANIFEST_PATH, 'utf8')), redirect_url: `http://${origin}/callback` };
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      return res.end(`<!doctype html><meta charset="utf-8"><title>RepMile agents</title>
<form action="https://github.com/settings/apps/new?state=${state}" method="post">
<input type="hidden" name="manifest" value="${esc(JSON.stringify(manifest))}">
<p>Cria o GitHub App <b>${esc(manifest.name)}</b> na sua conta com as permissões de <code>manifest.json</code>.</p>
<button type="submit">Continuar no GitHub</button></form>`);
    }
    if (url.pathname !== '/callback') { res.writeHead(404); return res.end(); }
    try {
      if (url.searchParams.get('state') !== state) throw new Error('state inválido; recomece');
      const code = url.searchParams.get('code');
      if (!/^[\w-]+$/.test(code ?? '')) throw new Error('code ausente');
      const r = await fetch(`${API}/app-manifests/${code}/conversions`, { method: 'POST', headers: HEADERS });
      const app = await r.json();
      if (!r.ok) throw new Error(`conversão recusada (HTTP ${r.status})`);
      const extra = permissionViolations(app.permissions, allowedPermissions());
      if (extra.length) throw new Error(`o app foi criado com permissões além do manifest (${extra.join(', ')}); apague-o em Settings → Developer settings e recomece. A chave NÃO foi guardada.`);
      storeKey(app.pem, cfg);
      saveConfig({ slug: app.slug, appId: app.id, clientId: app.client_id });
      console.log(`app criado: ${app.slug} (id ${app.id}, client id ${app.client_id}); chave no Keychain (${cfg.keychainService}).`);
      console.log(`próximo passo: instalar em https://github.com/apps/${app.slug}/installations/new (só o repositório ${cfg.repository}), depois: node tools/orchestration/github-app/register.mjs finish`);
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(`App ${app.slug} criado. Volte ao terminal.`);
      server.close();
    } catch (e) {
      console.error(`register: ${e.message}`);
      res.writeHead(400, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(e.message);
      server.close(); process.exitCode = 1;
    }
  });
  return server;
}

function create() {
  const server = registerServer();
  server.listen(0, '127.0.0.1', () => console.log(`abra no navegador: http://127.0.0.1:${server.address().port}/  (válido por 1 hora)`));
}

// Every check first; app.json is written last, only when all pass.
async function finish() {
  const cfg = loadAppConfig({});
  if (!cfg.appId) throw new Error('rode `register.mjs create` primeiro (appId vazio em app.json)');
  const allowed = allowedPermissions();
  const jwt = appJwt({ iss: cfg.clientId || cfg.appId, key: readPrivateKey({ cfg }) });
  const list = await (await fetch(`${API}/app/installations`, { headers: { ...HEADERS, Authorization: `Bearer ${jwt}` } })).json();
  const inst = Array.isArray(list) ? list.filter((i) => i.account?.login === 'GabrielCarvalhoM') : [];
  if (!Array.isArray(list) || list.length !== 1 || inst.length !== 1) throw new Error(`esperava exatamente 1 instalação, na conta GabrielCarvalhoM; achei ${Array.isArray(list) ? list.length : 0}`);
  const i = inst[0];
  if (i.repository_selection !== 'selected') throw new Error('a instalação tem acesso a todos os repositórios; mude para "Only select repositories" → MyApp');
  const extra = permissionViolations(i.permissions, allowed);
  if (extra.length) throw new Error(`a instalação tem permissões além do manifest: ${extra.join(', ')}`);
  if ((i.events ?? []).length) throw new Error(`a instalação assina eventos (${i.events.join(', ')}); o app não usa webhooks`);
  const bot = await (await fetch(`${API}/users/${encodeURIComponent(`${cfg.slug}[bot]`)}`, { headers: HEADERS })).json();
  if (bot.type !== 'Bot' || !bot.id || bot.login !== `${cfg.slug}[bot]`) throw new Error(`usuário ${cfg.slug}[bot] não encontrado`);
  const t = await mintToken({ cfg: { ...cfg, installationId: String(i.id) }, allowed });
  const repos = await (await fetch(`${API}/installation/repositories`, { headers: { ...HEADERS, Authorization: `Bearer ${t.token}` } })).json();
  const names = (repos.repositories ?? []).map((r) => r.full_name);
  if (repos.total_count !== 1 || names.length !== 1 || names[0] !== `GabrielCarvalhoM/${cfg.repository}`) throw new Error(`a instalação vê ${names.join(', ') || 'nenhum repositório'}; deve ver só GabrielCarvalhoM/${cfg.repository}`);
  saveConfig({ installationId: i.id, botUserId: bot.id });
  console.log(`instalação ${i.id} ok · bot ${cfg.slug}[bot] (id ${bot.id}) · repositório ${names[0]} · permissões ${Object.entries(i.permissions).map(([k, v]) => `${k}:${v}`).join(', ')}`);
}

const isMain = () => { try { return realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url)); } catch { return false; } };
if (isMain()) {
  const cmd = process.argv[2];
  (cmd === 'create' ? Promise.resolve(create()) : cmd === 'finish' ? finish() : Promise.reject(new Error('uso: register.mjs create|finish')))
    .catch((e) => { console.error(`register: ${e.message}`); process.exitCode = 1; });
}
