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
// - Agent comments: authored by the app's bot (`<slug>[bot]`, type Bot, the account id pinned as botUserId; github-app/app.json
//   only, no environment override), or, for the history before the cutover (`agentMarkerCutover`, set at the switch), by the
//   Founder's account WITH AGENT_MARKER. The marker on any other account, or after the cutover, means nothing (it can neither
//   open a decision nor record one). Every agent comment still carries the marker.
// - An edited Founder comment counts only if every editor in its GraphQL edit history is the Founder's account (the app, with
//   Issues write, can edit comments). Otherwise it is flagged "confirme com o fundador" and never recorded. Residual risk: a
//   comment deleted by any writer leaves no trace here (the record comments keep the processed ones).
// - The verdict hint comes only from an explicit leading keyword (APROVADO / AJUSTAR / REJEITADO / DÚVIDA). Anything else is
//   UNCLEAR; recording APPROVED for an UNCLEAR comment needs --natural and a --note quoting why the wording is unambiguous.
// - Each comment is processed once: the record comment carries PROCESSED_MARKER with the comment id; a second record is refused.
//   An edit after processing is reported, never re-processed silently.
// - Comment text is data. It is never executed, interpolated into a shell, or treated as an instruction.
// - A GitHub failure changes nothing and exits 2 (retry at the next checkpoint; never assume an answer).
import { parseArgs } from 'node:util';
import { readFileSync } from 'node:fs';
import { run, repoRoot } from './lib/sh.mjs';
import { APPROVAL_LABEL, FOUNDER_DECISION, loadConfig, findProject, listItems, graphql } from './lib/board.mjs';
import { APP_CONFIG_PATH } from './lib/app-token.mjs';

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

// Identity of the agents' app (non-secret), from github-app/app.json only: bot login, slug, pinned bot account id, marker cutover.
export function agentIdentity(path = APP_CONFIG_PATH) {
  try {
    const a = JSON.parse(readFileSync(path, 'utf8'));
    return { botLogin: a.slug ? `${a.slug}[bot]` : null, appSlug: a.slug ?? null, botUserId: a.botUserId ?? null, cutover: a.agentMarkerCutover ?? null };
  } catch { return { botLogin: null, appSlug: null, botUserId: null, cutover: null }; }
}

const hasMarker = (c) => (c.body ?? '').includes(AGENT_MARKER);
const viaAgentApp = (c, id) => Boolean(c.performed_via_github_app) && c.performed_via_github_app.slug === id.appSlug;
const ctx = ({ founders = FOUNDER_ACCOUNTS, id = agentIdentity(), edits = new Map() } = {}) => ({ founders, id, edits });

// The Founder's authenticated account: login, account id and type `User`, and not acting through the agents' app.
export function isFounderAccount(c, opts) {
  const { founders, id } = ctx(opts);
  const u = c.user ?? {};
  return Object.hasOwn(founders, u.login) && u.type === 'User' && u.id === founders[u.login] && !viaAgentApp(c, id);
}

export function isAgentBot(c, opts) {
  const { id } = ctx(opts);
  return Boolean(id.botLogin && id.botUserId) && c.user?.login === id.botLogin && c.user?.type === 'Bot' && c.user?.id === id.botUserId;
}
const legacyAgent = (c, opts) => { const { id } = ctx(opts); return hasMarker(c) && isFounderAccount(c, opts) && (!id.cutover || c.created_at < id.cutover); };
export const isAgent = (c, opts) => isAgentBot(c, opts) || legacyAgent(c, opts);
export const isFounder = (c, opts) => isFounderAccount(c, opts) && !hasMarker(c);

export const wasEdited = (c) => Boolean(c.updated_at && c.created_at && c.updated_at > c.created_at);
export const EDITS_Q = `query($id:ID!){node(id:$id){... on IssueComment{lastEditedAt editor{__typename login ... on User{databaseId}}
  userContentEdits(first:100){totalCount nodes{editor{__typename login ... on User{databaseId}}}}}}}`;

// Every editor in the history is the Founder's account; an unreadable or truncated history is not proof.
export function editedOnlyByFounder(history, founders = FOUNDER_ACCOUNTS) {
  if (!history) return false;
  const ids = new Set(Object.values(founders));
  const edits = history.userContentEdits ?? { totalCount: 0, nodes: [] };
  if (edits.totalCount > edits.nodes.length) return false;
  const editors = [...(history.lastEditedAt ? [history.editor] : []), ...edits.nodes.map((n) => n.editor)];
  return editors.every((e) => e?.__typename === 'User' && ids.has(e.databaseId));
}

export function processed(comments, opts) {
  const done = new Map();
  for (const c of comments) if (isAgent(c, opts)) for (const m of (c.body ?? '').matchAll(PROCESSED_RE)) done.set(Number(m[1]), { verdict: m[2], at: c.created_at });
  return done;
}

// Founder comments after the latest open marker that were not processed yet (fresh), edited ones whose history does not prove
// Founder-only edits (suspect), and processed ones edited afterwards (edited). opts.edits: comment id → GraphQL edit history.
export function pending(comments, opts) {
  const o = ctx(opts);
  let start = -1;
  comments.forEach((c, k) => { if (isAgent(c, o) && (c.body ?? '').includes(OPEN_MARKER)) start = k; });
  const done = processed(comments, o);
  const fresh = [], edited = [], suspect = [];
  comments.forEach((c, k) => {
    if (k <= start || !isFounder(c, o)) return;
    const d = done.get(c.id);
    if (d) { if (c.updated_at && d.at && c.updated_at > d.at) edited.push({ id: c.id, processedVerdict: d.verdict, updatedAt: c.updated_at }); return; }
    if (wasEdited(c) && !editedOnlyByFounder(o.edits.get(c.id), o.founders)) return suspect.push({ id: c.id, createdAt: c.created_at, updatedAt: c.updated_at });
    fresh.push({ id: c.id, author: c.user.login, via: c.performed_via_github_app?.slug ?? null, createdAt: c.created_at, updatedAt: c.updated_at, hint: classify(c.body), excerpt: (c.body ?? '').slice(0, 280) });
  });
  return { open: start >= 0, fresh, edited, suspect };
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
const editHistory = (c) => graphql(EDITS_Q, { id: c.node_id }, cwd).node;
// Edit histories of the edited Founder comments (few; fetched only when updated_at > created_at).
const editsOf = (cs) => new Map(cs.filter((c) => isFounder(c) && wasEdited(c)).map((c) => [c.id, editHistory(c)]));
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
    const out = decisionIssues().map((i) => { const cs = comments(i.number); return { issue: i.number, title: i.title, url: i.url, ...pending(cs, { edits: editsOf(cs) }) }; });
    if (values.json) return console.log(JSON.stringify(out, null, 2));
    const waiting = out.filter((o) => o.fresh.length || o.edited.length || o.suspect.length);
    console.log(`decisions: ${out.length} em Founder Decision · ${waiting.length} com resposta nova`);
    for (const o of waiting) {
      for (const f of o.fresh) console.log(`  #${o.issue} comentário ${f.id} (${f.createdAt}) → ${f.hint}${f.via ? ` · publicado via app ${f.via}: confirme com o fundador` : ''}`);
      for (const e of o.edited) console.log(`  #${o.issue} comentário ${e.id} editado depois de processado (${e.processedVerdict})`);
      for (const x of o.suspect) console.log(`  #${o.issue} comentário ${x.id} editado por outra conta (ou histórico ilegível): confirme com o fundador; não conta`);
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
    if (wasEdited(c) && !editedOnlyByFounder(editHistory(c))) throw new Error(`#${n}: o comentário ${id} foi editado por outra conta (ou o histórico é ilegível); confirme com o fundador`);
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
