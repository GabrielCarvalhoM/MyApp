#!/usr/bin/env node
// Founder-run helper for the agents' GitHub App (#29). docs/engineering/GITHUB_APP_SETUP.md. Agents never run it.
//
//   register.mjs create   GitHub App Manifest flow on http://localhost: the Founder confirms on github.com, the private key goes
//                         straight into the macOS Keychain (never to disk, stdout or a log); app id / client id go to app.json.
//   register.mjs finish   after installing the app: fills installationId and botUserId in app.json and checks the installation
//                         (this repository only, permissions no wider than the manifest).
//
// Prints identifiers only (app id, client id, installation id, bot id): none is a secret. The client secret and the webhook
// secret returned by GitHub are discarded (the app uses neither OAuth nor webhooks).
import { createServer } from 'node:http';
import { randomBytes } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { APP_CONFIG_PATH, MANIFEST_PATH, allowedPermissions, appJwt, loadAppConfig, permissionViolations, readPrivateKey, getToken } from '../lib/app-token.mjs';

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
}

async function create() {
  const cfg = loadAppConfig({});
  const state = randomBytes(16).toString('hex');
  const server = createServer(async (req, res) => {
    const url = new URL(req.url, 'http://localhost');
    const port = server.address().port;
    if (url.pathname === '/') {
      const manifest = { ...JSON.parse(readFileSync(MANIFEST_PATH, 'utf8')), redirect_url: `http://localhost:${port}/callback` };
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
  server.listen(0, '127.0.0.1', () => console.log(`abra no navegador: http://localhost:${server.address().port}/  (válido por 1 hora)`));
}

async function finish() {
  const cfg = loadAppConfig({});
  if (!cfg.appId) throw new Error('rode `register.mjs create` primeiro (appId vazio em app.json)');
  const jwt = appJwt({ iss: cfg.clientId || cfg.appId, key: readPrivateKey({ cfg }) });
  const list = await (await fetch(`${API}/app/installations`, { headers: { ...HEADERS, Authorization: `Bearer ${jwt}` } })).json();
  const inst = Array.isArray(list) ? list.filter((i) => i.account?.login === 'GabrielCarvalhoM') : [];
  if (inst.length !== 1) throw new Error(`esperava 1 instalação na conta GabrielCarvalhoM, achei ${inst.length}`);
  const i = inst[0];
  if (i.repository_selection !== 'selected') throw new Error('a instalação tem acesso a todos os repositórios; mude para "Only select repositories" → MyApp');
  const extra = permissionViolations(i.permissions, allowedPermissions());
  if (extra.length) throw new Error(`a instalação tem permissões além do manifest: ${extra.join(', ')}`);
  const bot = await (await fetch(`${API}/users/${encodeURIComponent(`${cfg.slug}[bot]`)}`, { headers: HEADERS })).json();
  if (bot.type !== 'Bot' || !bot.id) throw new Error(`usuário ${cfg.slug}[bot] não encontrado`);
  saveConfig({ installationId: i.id, botUserId: bot.id });
  const t = await getToken({ cfg: { ...cfg, installationId: String(i.id) } });
  const repos = await (await fetch(`${API}/installation/repositories`, { headers: { ...HEADERS, Authorization: `Bearer ${t.token}` } })).json();
  const names = (repos.repositories ?? []).map((r) => r.full_name);
  if (names.length !== 1 || names[0] !== `GabrielCarvalhoM/${cfg.repository}`) throw new Error(`a instalação vê ${names.join(', ') || 'nenhum repositório'}; deve ver só GabrielCarvalhoM/${cfg.repository}`);
  console.log(`instalação ${i.id} ok · bot ${cfg.slug}[bot] (id ${bot.id}) · repositório ${names[0]} · permissões ${Object.entries(i.permissions).map(([k, v]) => `${k}:${v}`).join(', ')}`);
}

const cmd = process.argv[2];
(cmd === 'create' ? create() : cmd === 'finish' ? finish() : Promise.reject(new Error('uso: register.mjs create|finish')))
  .catch((e) => { console.error(`register: ${e.message}`); process.exitCode = 1; });
