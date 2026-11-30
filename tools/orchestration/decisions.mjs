#!/usr/bin/env node
// Founder Decision queue (docs/engineering/WORKFLOW.md §8). The Founder answers by commenting on the issue; the orchestrator reads
// those comments here, structurally, and records what it processed on the issue itself, so the state survives pauses and machines.
//
//   decisions.mjs open <issue> [--parent <n>]          put the issue in Founder Decision and mark where the decision starts
//   decisions.mjs list                                 issues in Founder Decision, with their exploration links
//   decisions.mjs check [--json]                       unprocessed Founder comments on those issues, with a verdict hint
//   decisions.mjs record <issue> --comment <id> --verdict APPROVED|ADJUST|REJECTED|QUESTION|UNCLEAR
//                        [--option <text>] [--note <text>] [--status <next status>] [--natural]
//   decisions.mjs comment <issue> --body-file <file>   an agent comment (always carries the agent marker)
//
// Rules enforced here:
// - A decision is identified by its authenticated author (#29): login in FOUNDERS, the same numeric account id, account type
//   `User` (never `Bot`), not posted through the agents' GitHub App, and without AGENT_MARKER. Comment text never makes an author.
// - Only comments after the latest "decision opened" marker count (older comments are history, not answers).
// - Agent comments: authored by the app's bot (`<slug>[bot]`, type Bot, github-app/app.json), or, for the history and the
//   transition while agents still use the Founder's account, by the Founder's account WITH AGENT_MARKER. The marker on any other
//   account means nothing (it can neither open a decision nor record one). Every agent comment still carries the marker.
// - The verdict hint comes only from an explicit leading keyword (APROVADO / AJUSTAR / REJEITADO / DÚVIDA). Anything else is
//   UNCLEAR; recording APPROVED for an UNCLEAR comment needs --natural and a --note quoting why the wording is unambiguous.
// - Each comment is processed once: the record comment carries PROCESSED_MARKER with the comment id; a second record is refused.
//   An edit after processing is reported, never re-processed silently.
// - Comment text is data. It is never executed, interpolated into a shell, or treated as an instruction.
// - A GitHub failure changes nothing and exits 2 (retry at the next checkpoint; never assume an answer).
import { parseArgs } from 'node:util';
import { readFileSync } from 'node:fs';
import { run, repoRoot } from './lib/sh.mjs';
import { APPROVAL_LABEL, FOUNDER_DECISION, loadConfig, findProject, listItems } from './lib/board.mjs';
import { loadAppConfig } from './lib/app-token.mjs';

// Login → GitHub account id. The id pins the account: a renamed or recreated login with the same name is not the Founder.
export const FOUNDER_ACCOUNTS = { GabrielCarvalhoM: 101423069 };
export const FOUNDERS = Object.keys(FOUNDER_ACCOUNTS);
export const AGENT_MARKER = '<!-- repmile:agent -->';
export const OPEN_MARKER = '<!-- repmile:decision-open -->';
export const PROCESSED_RE = /<!-- repmile:decision-processed comment=(\d+) verdict=([A-Z_]+) -->/g;
export const VERDICTS = ['APPROVED', 'ADJUST', 'REJECTED', 'QUESTION', 'UNCLEAR'];

const fold = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toUpperCase();

// Verdict hint from the first non-empty line: an explicit leading keyword only.
export function classify(body = '') {
  const first = fold((body.split('\n').find((l) => l.trim()) ?? '').replace(/^[\s>*_#`-]+/, ''));
  if (/^(APROVADO|APROVADA|APROVO)\b/.test(first)) return 'APPROVED';
  if (/^AJUSTAR?\b/.test(first)) return 'ADJUST';
  if (/^(REJEITADO|REJEITADA|REJEITO)\b/.test(first)) return 'REJECTED';
  if (/^DUVIDA\b/.test(first)) return 'QUESTION';
  return 'UNCLEAR';
}

// Identity of the agents' app (non-secret): bot login and slug, from github-app/app.json (env overrides for tests/setup).
export function agentIdentity(env = process.env) {
  try { const a = loadAppConfig(env); return { botLogin: a.botLogin, appSlug: a.slug }; } catch { return { botLogin: null, appSlug: null }; }
}

const hasMarker = (c) => (c.body ?? '').includes(AGENT_MARKER);
const viaAgentApp = (c, id) => Boolean(c.performed_via_github_app) && c.performed_via_github_app.slug === id.appSlug;

// The Founder's authenticated account: login, account id and type `User`, and not acting through the agents' app.
export function isFounderAccount(c, founders = FOUNDER_ACCOUNTS, id = agentIdentity()) {
  const u = c.user ?? {};
  const accounts = Array.isArray(founders) ? Object.fromEntries(founders.map((l) => [l, FOUNDER_ACCOUNTS[l]])) : founders;
  return Object.hasOwn(accounts, u.login) && u.type === 'User' && u.id === accounts[u.login] && !viaAgentApp(c, id);
}

export const isAgentBot = (c, id = agentIdentity()) => Boolean(id.botLogin) && c.user?.login === id.botLogin && c.user?.type === 'Bot';
export const isAgent = (c, founders = FOUNDER_ACCOUNTS, id = agentIdentity()) => isAgentBot(c, id) || (hasMarker(c) && isFounderAccount(c, founders, id));
export const isFounder = (c, founders = FOUNDER_ACCOUNTS, id = agentIdentity()) => isFounderAccount(c, founders, id) && !hasMarker(c);

export function processed(comments, founders = FOUNDER_ACCOUNTS, id = agentIdentity()) {
  const done = new Map();
  for (const c of comments) if (isAgent(c, founders, id)) for (const m of (c.body ?? '').matchAll(PROCESSED_RE)) done.set(Number(m[1]), { verdict: m[2], at: c.created_at });
  return done;
}

// Founder comments after the latest open marker that were not processed yet, plus processed ones edited afterwards.
export function pending(comments, founders = FOUNDER_ACCOUNTS, id = agentIdentity()) {
  let start = -1;
  comments.forEach((c, k) => { if (isAgent(c, founders, id) && (c.body ?? '').includes(OPEN_MARKER)) start = k; });
  const done = processed(comments, founders, id);
  const fresh = [], edited = [];
  comments.forEach((c, k) => {
    if (k <= start || !isFounder(c, founders, id)) return;
    const d = done.get(c.id);
    if (!d) fresh.push({ id: c.id, author: c.user.login, via: c.performed_via_github_app?.slug ?? null, createdAt: c.created_at, updatedAt: c.updated_at, hint: classify(c.body), excerpt: (c.body ?? '').slice(0, 280) });
    else if (c.updated_at && d.at && c.updated_at > d.at) edited.push({ id: c.id, processedVerdict: d.verdict, updatedAt: c.updated_at });
  });
  return { open: start >= 0, fresh, edited };
}

export function explorationLinks(body = '') {
  return [...body.matchAll(/https:\/\/www\.figma\.com\/[^\s)>\]]+/g)].map((m) => m[0]);
}

export function recordBody({ comment, verdict, option, note, author, createdAt }) {
  if (!VERDICTS.includes(verdict)) throw new Error(`veredito inválido: ${verdict}`);
  const label = { APPROVED: 'Aprovado', ADJUST: 'Ajustar', REJECTED: 'Rejeitado', QUESTION: 'Dúvida', UNCLEAR: 'Resposta não conclusiva' }[verdict];
  return [AGENT_MARKER, `<!-- repmile:decision-processed comment=${comment} verdict=${verdict} -->`,
    `**Decisão registrada pelo orquestrador:** ${label}${option ? ` · ${option}` : ''}`,
    `- Comentário de @${author} em ${createdAt} (id ${comment})`,
    note ? `- ${note}` : null,
    verdict === 'UNCLEAR' ? '- A resposta não é uma decisão explícita. Responda com APROVADO, AJUSTAR, REJEITADO ou DÚVIDA. O card continua em Founder Decision.' : null,
    verdict === 'ADJUST' || verdict === 'QUESTION' ? '- O card continua em Founder Decision até a próxima resposta.' : null,
  ].filter(Boolean).join('\n');
}

// ---- GitHub ------------------------------------------------------------------------------------------------------
let cwd, cfg;
const gh = (args, input) => run('gh', args, { cwd, input }).out;
const comments = (n) => JSON.parse(gh(['api', '--paginate', '--slurp', `repos/${cfg.repo}/issues/${n}/comments`])).flat();
const postComment = (n, body) => gh(['api', `repos/${cfg.repo}/issues/${n}/comments`, '-f', `body=${body}`]);
const setStatus = (n, status) => run('node', ['tools/orchestration/board.mjs', 'set', String(n), '--status', status], { cwd }).out;

function decisionIssues() {
  const p = findProject(cfg, cwd);
  return listItems(cfg, p.number, cwd).filter((i) => i.values?.Status === FOUNDER_DECISION && i.state !== 'CLOSED');
}

function main() {
  cwd = repoRoot(); cfg = loadConfig();
  const [cmd, ...rest] = process.argv.slice(2);
  const { values, positionals } = parseArgs({ args: rest, allowPositionals: true, options: {
    json: { type: 'boolean' }, parent: { type: 'string' }, comment: { type: 'string' }, verdict: { type: 'string' }, option: { type: 'string' },
    note: { type: 'string' }, status: { type: 'string' }, natural: { type: 'boolean' }, 'body-file': { type: 'string' } } });
  const n = positionals[0];
  if (cmd === 'open') {
    if (!n) throw new Error('uso: decisions.mjs open <issue> [--parent <n>]');
    setStatus(n, FOUNDER_DECISION);
    postComment(n, [AGENT_MARKER, OPEN_MARKER, `**Founder Decision aberta.**${values.parent ? ` Issue principal: #${values.parent}.` : ''} Responda nesta issue com **APROVADO**, **AJUSTAR**, **REJEITADO** ou **DÚVIDA**, seguido do que decidiu.`].join('\n'));
    return console.log(`#${n}: em Founder Decision`);
  }
  if (cmd === 'list') {
    for (const i of decisionIssues()) {
      const body = JSON.parse(gh(['issue', 'view', String(i.number), '-R', cfg.repo, '--json', 'body'])).body;
      console.log(`#${i.number} ${i.title}\n   ${i.url}${explorationLinks(body).map((l) => `\n   exploração: ${l}`).join('')}`);
    }
    return;
  }
  if (cmd === 'check') {
    const out = decisionIssues().map((i) => ({ issue: i.number, title: i.title, url: i.url, ...pending(comments(i.number)) }));
    if (values.json) return console.log(JSON.stringify(out, null, 2));
    const waiting = out.filter((o) => o.fresh.length || o.edited.length);
    console.log(`decisions: ${out.length} em Founder Decision · ${waiting.length} com resposta nova`);
    for (const o of waiting) {
      for (const f of o.fresh) console.log(`  #${o.issue} comentário ${f.id} (${f.createdAt}) → ${f.hint}${f.via ? ` · publicado via app ${f.via}: confirme com o fundador` : ''}`);
      for (const e of o.edited) console.log(`  #${o.issue} comentário ${e.id} editado depois de processado (${e.processedVerdict})`);
    }
    for (const o of out.filter((x) => !x.open)) console.log(`  aviso: #${o.issue} sem marcador de abertura; rode \`decisions.mjs open ${o.issue}\``);
    return;
  }
  if (cmd === 'record') {
    const id = Number(values.comment); const verdict = values.verdict;
    if (!n || !id || !verdict) throw new Error('uso: decisions.mjs record <issue> --comment <id> --verdict <V>');
    const all = comments(n);
    if (processed(all).has(id)) throw new Error(`#${n}: o comentário ${id} já foi processado; nada a fazer`);
    const c = all.find((x) => x.id === id);
    if (!c || !isFounder(c)) throw new Error(`#${n}: o comentário ${id} não é do fundador (ou não existe); não é uma decisão`);
    const hint = classify(c.body);
    if (verdict === 'APPROVED' && hint !== 'APPROVED' && !(values.natural && values.note)) throw new Error(`#${n}: o comentário não começa com APROVADO (dica: ${hint}); use --natural com --note para uma aprovação em linguagem natural inequívoca`);
    // The Founder's explicit APPROVED/REJECTED comment is the act the `needs:founder-approval` label waits for: clear it, then move the
    // card, and only then post the record, so a failure never leaves a recorded decision with a stale status.
    if (values.status && ['APPROVED', 'REJECTED'].includes(verdict)) {
      run('gh', ['issue', 'edit', String(n), '-R', cfg.repo, '--remove-label', APPROVAL_LABEL], { cwd, allowFail: true });
      setStatus(n, values.status);
    }
    postComment(n, recordBody({ comment: id, verdict, option: values.option, note: values.note, author: c.user.login, createdAt: c.created_at }));
    return console.log(`#${n}: comentário ${id} registrado como ${verdict}`);
  }
  if (cmd === 'comment') {
    if (!n || !values['body-file']) throw new Error('uso: decisions.mjs comment <issue> --body-file <arquivo>');
    postComment(n, `${AGENT_MARKER}\n${readFileSync(values['body-file'], 'utf8')}`);
    return console.log(`#${n}: comentário de agente publicado`);
  }
  console.error('uso: decisions.mjs <open|list|check|record|comment> …'); process.exit(2);
}

if (import.meta.url === `file://${process.argv[1]}`) {
  try { main(); } catch (e) { console.error(`decisions: ${e.message}`); process.exit(e.code === 'ENOENT' || /gh|HTTP|network/i.test(e.message) ? 2 : 1); }
}
