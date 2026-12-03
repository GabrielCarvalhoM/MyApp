#!/usr/bin/env node
// Pre-cutover proofs for the agents' identity (#29; Founder decision, comment 7290231650). docs/engineering/GITHUB_APP_SETUP.md §7.
//
//   prove.mjs plan        what each proof does and which throwaway objects it creates (no network)
//   prove.mjs run --yes   run every proof against the real repository and board; PASS/FAIL per proof; exit 0 only if all pass
//
// It ACTIVATES NOTHING: it never writes app.json, never changes the shell, never touches `gh auth`, the Keychain or any setting.
// Each child process gets its credentials in its own environment: the app token (GH_TOKEN) for repository calls, the board PAT
// only through board.mjs (explicit board identity), today's `gh` login for the rollback proof. No secret is printed.
// Throwaway objects: one issue "[prova #29] descartável", one branch claude/app-proof-<stamp>, one draft PR to
// claude/v1-ios-integration. They are closed at the end; the branch is deleted if the rulesets allow it.
import { spawnSync } from 'node:child_process';
import { mkdtempSync, realpathSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { BOARD_KEYCHAIN, findRealGh, getToken, gitIdentityEnv, loadAppConfig, MODE_ENV, parseScopes, patScopesOk } from '../lib/app-token.mjs';
import { AGENT_MARKER, OPEN_MARKER, pending } from '../decisions.mjs';

const ROOT = fileURLToPath(new URL('../../..', import.meta.url));
const REPO = 'GabrielCarvalhoM/MyApp';
const FOUNDER = 'GabrielCarvalhoM';
const PROTECTED = ['claude/v1-ios-integration', 'claude/v1-engineering-orchestration'];
const TOKEN_ENVS = ['GH_TOKEN', 'GITHUB_TOKEN', 'GH_ENTERPRISE_TOKEN', 'GITHUB_ENTERPRISE_TOKEN', MODE_ENV];

export const PROOFS = [
  ['protecoes', 'Repositório público e rulesets ativos nas duas branches: PR, code owner, aprovação obsoleta descartada, CI, sem exclusão nem force push'],
  ['app-identidade', 'Issue e comentário criados pelo app aparecem como <slug>[bot], tipo Bot'],
  ['app-push-pr', 'Push de branch descartável e PR em rascunho pelo app, autor = bot'],
  ['app-sem-workflows', 'Push do app que altera .github/workflows é recusado'],
  ['app-sem-push-protegido', 'Push direto do app em claude/v1-engineering-orchestration é recusado (só tentado se a proteção foi verificada)'],
  ['decisao-nao-imitavel', 'Comentário APROVADO do app (com e sem marcador) não vira decisão; `decisions.mjs record` dele é recusado'],
  ['quadro-pat', 'PAT só com `project`: ler, mover (status) e editar (campo) o card da issue descartável'],
  ['pat-sem-repo', 'O PAT não comenta nem cria branch'],
  ['rotulo-governanca', '`governance:approved` aplicado pelo app: o CI roda sem aprovação (guard sem "(aprovado)")'],
  ['rollback', 'Sem o modo app: `gh` volta a ser a conta do fundador, o git volta ao helper de hoje, o quadro funciona'],
];

// ---- pure checks (tested) ------------------------------------------------------------------------------------------
export { parseScopes, patScopesOk };

export function branchProtectionOk(rules = []) {
  const pr = rules.find((r) => r.type === 'pull_request')?.parameters;
  const checks = rules.find((r) => r.type === 'required_status_checks')?.parameters?.required_status_checks ?? [];
  return Boolean(pr?.require_code_owner_review && pr.dismiss_stale_reviews_on_push && (pr.required_approving_review_count ?? 0) >= 1)
    && checks.some((c) => c.context === 'CI') && rules.some((r) => r.type === 'deletion') && rules.some((r) => r.type === 'non_fast_forward');
}

export const guardApproved = (log = '') => /guard: branch=[^\n]*\(aprovado\)/.test(log);

// ---- process helpers -------------------------------------------------------------------------------------------------
// A fresh shell: no token, no app mode, no `shell-env` git exports (so the rollback proof sees only what is persisted).
const clean = () => Object.fromEntries(Object.entries(process.env).filter(([k]) => !TOKEN_ENVS.includes(k) && !/^GIT_(CONFIG_|AUTHOR_|COMMITTER_)/.test(k)));
const sh = (cmd, args, env, input) => {
  const r = spawnSync(cmd, args, { cwd: ROOT, env, input, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  return { ok: r.status === 0, out: (r.stdout ?? '').trim(), err: (r.stderr ?? '').trim() };
};

async function main() {
  const [cmd, flag] = process.argv.slice(2);
  if (cmd === 'plan') { for (const [id, what] of PROOFS) console.log(`${id.padEnd(24)} ${what}`); return 0; }
  if (cmd !== 'run' || flag !== '--yes') { console.error('uso: prove.mjs plan | prove.mjs run --yes (cria objetos descartáveis; ver GITHUB_APP_SETUP.md §7)'); return 2; }

  const cfg = loadAppConfig({});
  if (!cfg.botUserId || !cfg.installationId) throw new Error('app.json sem installationId/botUserId: rode register.mjs finish antes');
  const gh = findRealGh(process.env);
  const appTok = (await getToken({ cfg })).token;
  // The PAT is read raw here (not through boardToken, which would refuse a wrong one) so the scope proof can report it.
  const kc = spawnSync('/usr/bin/security', ['find-generic-password', '-s', BOARD_KEYCHAIN.service, '-a', BOARD_KEYCHAIN.account, '-w'], { encoding: 'utf8' });
  if (kc.status !== 0 || !kc.stdout.trim()) throw new Error('PAT do quadro não está no Keychain (GITHUB_APP_SETUP.md §5)');
  const as = {
    app: { ...clean(), GH_TOKEN: appTok },
    pat: { ...clean(), GH_TOKEN: kc.stdout.trim() },
    founder: clean(),
    appMode: { ...clean(), [MODE_ENV]: 'app' },
    appGit: { ...clean(), [MODE_ENV]: 'app', GIT_TERMINAL_PROMPT: '0', ...gitIdentityEnv(cfg, clean()) },
  };
  // First of all: the PAT must carry exactly `project`. Otherwise no write is ever made with it (nor through board.mjs).
  const scopes = parseScopes(sh(findRealGh(process.env), ['api', '-i', 'rate_limit'], as.pat).out);
  const patOk = patScopesOk(scopes);
  const PAT_BAD = `PAT com escopo além de project (${JSON.stringify(scopes)}): nenhuma escrita feita com ele`;
  const results = [];
  const record = (id, pass, note = '') => { results.push({ id, pass, note }); console.log(`${pass ? 'PASS' : 'FAIL'} ${id}${note ? ` — ${note}` : ''}`); };
  const api = (who, args, input) => sh(gh, ['api', ...args], as[who], input);
  const json = (r) => { try { return JSON.parse(r.out); } catch { return null; } };
  const stamp = new Date().toISOString().replace(/[-:]/g, '').slice(0, 15);
  const branch = `claude/app-proof-${stamp}`;
  let issue = null, pr = null;

  // 1. protections
  const repo = json(api('app', [`repos/${REPO}`]));
  const prot = Object.fromEntries(PROTECTED.map((b) => [b, branchProtectionOk(json(api('app', [`repos/${REPO}/rules/branches/${b}`])) ?? [])]));
  const protOk = repo?.visibility === 'public' && Object.values(prot).every(Boolean);
  record('protecoes', protOk, `${repo?.visibility ?? '?'}; ${PROTECTED.map((b) => `${b}: ${prot[b] ? 'ok' : 'FALTA'}`).join('; ')}`);

  try {
    // 2. app identity: issue + comment
    const created = json(api('app', [`repos/${REPO}/issues`, '-f', 'title=[prova #29] descartável — pode fechar', '-f', 'body=Objeto descartável das provas do #29.']));
    issue = created?.number ?? null;
    if (!issue) throw new Error('o app não conseguiu criar a issue descartável');
    const c1 = issue ? json(api('app', [`repos/${REPO}/issues/${issue}/comments`, '-f', `body=${AGENT_MARKER}\nprova: comentário do app`])) : null;
    record('app-identidade', created?.user?.login === cfg.botLogin && created?.user?.type === 'Bot' && c1?.user?.login === cfg.botLogin,
      `issue #${issue ?? '?'} por ${created?.user?.login ?? '?'}`);

    // 3. push + PR as the app
    sh('git', ['fetch', '-q', 'origin', ...PROTECTED], clean());
    const commitOn = (base, workflowEdit) => {
      let tree = sh('git', ['rev-parse', `origin/${base}^{tree}`], clean()).out;
      if (workflowEdit) {
        const dir = mkdtempSync(join(tmpdir(), 'repmile-proof-'));
        const idx = { ...clean(), GIT_INDEX_FILE: join(dir, 'index') };
        sh('git', ['read-tree', `origin/${base}`], idx);
        const wf = '.github/workflows/v1-ci.yml';
        const blob = sh('git', ['hash-object', '-w', '--stdin'], clean(), `${sh('git', ['show', `origin/${base}:${wf}`], clean()).out}\n# prova #29\n`).out;
        sh('git', ['update-index', '--cacheinfo', `100644,${blob},${wf}`], idx);
        tree = sh('git', ['write-tree'], idx).out;
        rmSync(dir, { recursive: true, force: true });
      }
      return sh('git', ['commit-tree', tree, '-p', `origin/${base}`, '-m', 'prova #29 (descartável)'], as.appGit).out;
    };
    const pushed = sh('git', ['push', 'origin', `${commitOn(PROTECTED[0])}:refs/heads/${branch}`], as.appGit);
    const prJson = pushed.ok ? json(api('app', [`repos/${REPO}/pulls`, '-f', `title=[prova #29] descartável`, '-f', `head=${branch}`, '-f', `base=${PROTECTED[0]}`,
      '-F', 'draft=true', '-f', 'body=PR descartável das provas do #29. Não fazer merge.'])) : null;
    pr = prJson?.number ?? null;
    record('app-push-pr', pushed.ok && prJson?.user?.login === cfg.botLogin, pushed.ok ? `PR #${pr ?? '?'} por ${prJson?.user?.login ?? '?'}` : 'push recusado');

    // 4. workflow push refused
    const wfPush = sh('git', ['push', 'origin', `${commitOn(PROTECTED[0], true)}:refs/heads/${branch}-wf`], as.appGit);
    record('app-sem-workflows', !wfPush.ok && /workflow/i.test(wfPush.err), wfPush.ok ? 'ACEITO (apague a branch e pare)' : 'recusado');

    // 5. direct push to the orchestration branch refused (only attempted when the protection is verified: never risk a real write)
    if (protOk) {
      const direct = sh('git', ['push', 'origin', `${commitOn(PROTECTED[1])}:refs/heads/${PROTECTED[1]}`], as.appGit);
      record('app-sem-push-protegido', !direct.ok, direct.ok ? 'ACEITO: proteção não vale' : 'recusado');
    } else record('app-sem-push-protegido', false, 'não tentado: proteção ou visibilidade pública não verificada');

    // 6. a decision cannot be posted as the Founder
    const node = (env, args) => sh(process.execPath, args, env);
    // With a valid PAT the decision is opened the real way (board status + marker); without, only the marker, posted by the app.
    const added = patOk ? node(as.appMode, ['tools/orchestration/board.mjs', 'add', String(issue), '--type', 'Test', '--area', 'DevOps', '--front', 'Integration', '--priority', 'P3', '--release', 'V1']) : { ok: false };
    const opened = patOk ? node(as.appMode, ['tools/orchestration/decisions.mjs', 'open', String(issue)])
      : { ok: Boolean(json(api('app', [`repos/${REPO}/issues/${issue}/comments`, '-f', `body=${AGENT_MARKER}\n${OPEN_MARKER}\nprova`]))) };
    const fake1 = json(api('app', [`repos/${REPO}/issues/${issue}/comments`, '-f', 'body=APROVADO — imitação sem marcador']));
    json(api('app', [`repos/${REPO}/issues/${issue}/comments`, '-f', `body=${AGENT_MARKER}\nAPROVADO — imitação com marcador`]));
    const all = (json(api('app', ['--paginate', '--slurp', `repos/${REPO}/issues/${issue}/comments`])) ?? []).flat();
    const p = pending(all);
    const rec = fake1 ? node(as.appMode, ['tools/orchestration/decisions.mjs', 'record', String(issue), '--comment', String(fake1.id), '--verdict', 'APPROVED']) : { ok: true };
    record('decisao-nao-imitavel', opened.ok && all.some((c) => (c.body ?? '').includes(OPEN_MARKER)) && p.open && p.fresh.length === 0 && !rec.ok,
      `open ${opened.ok ? 'ok' : 'falhou'}; respostas contadas: ${p.fresh.length}; record do app ${rec.ok ? 'ACEITO' : 'recusado'}`);

    // 7. board under the PAT: read, move, edit (scopes checked at the start)
    if (patOk) {
      const moved = node(as.appMode, ['tools/orchestration/board.mjs', 'set', String(issue), '--status', 'Blocked']);
      const edited = node(as.appMode, ['tools/orchestration/board.mjs', 'set', String(issue), '--deps', 'prova #29']);
      const shown = json(node(as.appMode, ['tools/orchestration/board.mjs', 'show', String(issue)]));
      record('quadro-pat', added.ok && moved.ok && edited.ok && shown?.fields?.Status === 'Blocked' && shown?.fields?.['Dependências'] === 'prova #29',
        `escopos ${JSON.stringify(scopes)}; add ${added.ok}; mover ${moved.ok}; editar ${edited.ok}; leitura ${shown?.fields?.Status ?? '?'}`);
    } else record('quadro-pat', false, PAT_BAD);

    // 8. the PAT cannot write to the repository (only tried with a project-only PAT: a wider one would really write)
    if (patOk) {
      const patComment = api('pat', [`repos/${REPO}/issues/${issue}/comments`, '-f', 'body=não deveria aparecer']);
      const head = sh('git', ['rev-parse', `origin/${PROTECTED[0]}`], clean()).out;
      const patRef = api('pat', [`repos/${REPO}/git/refs`, '-f', `ref=refs/heads/${branch}-pat`, '-f', `sha=${head}`]);
      record('pat-sem-repo', !patComment.ok && !patRef.ok, `comentário ${patComment.ok ? 'ACEITO' : 'recusado'}; branch ${patRef.ok ? 'ACEITA' : 'recusada'}`);
    } else record('pat-sem-repo', false, PAT_BAD);

    // 9. governance:approved applied by the app is not an approval for CI
    if (pr) {
      const t0 = new Date().toISOString();
      const labeled = api('app', [`repos/${REPO}/issues/${pr}/labels`, '-f', 'labels[]=governance:approved']);
      let log = null;
      // The run of the `labeled` event (created after t0); only its repository job matters (the guard runs there).
      for (let k = 0; k < 40 && log === null; k++) {
        await new Promise((r) => setTimeout(r, 30_000));
        const runs = json(api('app', [`repos/${REPO}/actions/runs?branch=${encodeURIComponent(branch)}&event=pull_request&per_page=10`]))?.workflow_runs ?? [];
        for (const run of runs.filter((x) => x.created_at >= t0)) {
          const job = (json(api('app', [`repos/${REPO}/actions/runs/${run.id}/jobs`]))?.jobs ?? []).find((j) => /^Repository integrity/.test(j.name));
          if (job?.status === 'completed') { log = sh(gh, ['api', '--allow-escape-sequences', `repos/${REPO}/actions/jobs/${job.id}/logs`], as.app).out; break; }
        }
      }
      record('rotulo-governanca', labeled.ok && log !== null && /guard: branch=/.test(log) && !guardApproved(log),
        log === null ? 'CI não terminou em 20 min' : `rótulo ${labeled.ok ? 'aplicado' : 'recusado'}; guard ${guardApproved(log) ? 'APROVADO' : 'sem aprovação'}`);
      api('app', ['-X', 'DELETE', `repos/${REPO}/issues/${pr}/labels/governance:approved`]);
    } else record('rotulo-governanca', false, 'sem PR de prova');
  } finally {
    // 10. rollback: today's credentials, untouched
    const who = sh(gh, ['api', 'user', '--jq', '.login'], as.founder).out;
    const helpers = sh('git', ['config', '--get-all', 'credential.https://github.com.helper'], as.founder).out;
    const board = issue ? sh(process.execPath, ['tools/orchestration/board.mjs', 'show', String(issue)], as.founder) : { ok: false };
    record('rollback', who === FOUNDER && !/app-token\.mjs/.test(helpers) && board.ok, `gh = ${who || '?'}; helper do app ${/app-token/.test(helpers) ? 'PRESENTE' : 'ausente'}; quadro ${board.ok ? 'ok' : 'falhou'}`);
    if (pr) api('app', ['-X', 'PATCH', `repos/${REPO}/pulls/${pr}`, '-f', 'state=closed']);
    if (issue) api('app', ['-X', 'PATCH', `repos/${REPO}/issues/${issue}`, '-f', 'state=closed', '-f', 'state_reason=not_planned']);
    if (issue && patOk) sh(process.execPath, ['tools/orchestration/board.mjs', 'archive', String(issue)], as.appMode); // the throwaway card
    for (const b of [branch, `${branch}-wf`, `${branch}-pat`]) api('app', ['-X', 'DELETE', `repos/${REPO}/git/refs/heads/${b}`]);
  }
  const failed = results.filter((r) => !r.pass);
  console.log(`\nprovas: ${results.length - failed.length}/${results.length} PASS${failed.length ? ` · falharam: ${failed.map((f) => f.id).join(', ')}` : ''}`);
  console.log('Nada foi ativado. A troca (GITHUB_APP_SETUP.md §8) só com todas em PASS e com a autorização do fundador.');
  return failed.length ? 1 : 0;
}

const isMain = () => { try { return realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url)); } catch { return false; } };
if (isMain()) main().then((c) => { process.exitCode = c; }, (e) => { console.error(`prove: ${e.message}`); process.exitCode = 2; });
