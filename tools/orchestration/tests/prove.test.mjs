import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { PROOFS, branchProtectionOk, guardApproved, parseScopes, patScopesOk } from '../github-app/prove.mjs';

const SRC = readFileSync(fileURLToPath(new URL('../github-app/prove.mjs', import.meta.url)), 'utf8');

test('the proofs cover every item of the Founder decision (7290231650)', () => {
  assert.deepEqual(PROOFS.map(([id]) => id), ['protecoes', 'app-identidade', 'app-push-pr', 'app-sem-workflows', 'app-sem-push-protegido',
    'decisao-nao-imitavel', 'quadro-pat', 'pat-sem-repo', 'rotulo-governanca', 'rollback']);
});

test('PAT scopes: exactly `project` (read:project tolerated); anything else fails', () => {
  assert.deepEqual(parseScopes('HTTP/2.0 200 OK\nX-Oauth-Scopes: project\nX-Accepted-Oauth-Scopes: \n'), ['project']);
  assert.equal(patScopesOk(['project']), true);
  assert.equal(patScopesOk(['project', 'read:project']), true);
  for (const s of [['project', 'repo'], ['project', 'public_repo'], ['read:project'], ['project', 'workflow'], [], null]) assert.equal(patScopesOk(s), false, JSON.stringify(s));
  assert.equal(parseScopes('HTTP/2.0 200 OK\n'), null); // fine-grained or app tokens send no scopes: not accepted as the board PAT
});

test('branch protection is verified from the active rules, never assumed', () => {
  const rules = [{ type: 'deletion' }, { type: 'non_fast_forward' },
    { type: 'pull_request', parameters: { require_code_owner_review: true, dismiss_stale_reviews_on_push: true, required_approving_review_count: 1 } },
    { type: 'required_status_checks', parameters: { required_status_checks: [{ context: 'CI' }] } }];
  assert.equal(branchProtectionOk(rules), true);
  // Today's integration ruleset (read on 30/11): code-owner review off, 0 approvals → not enough.
  const today = rules.map((r) => (r.type === 'pull_request' ? { ...r, parameters: { ...r.parameters, require_code_owner_review: false, required_approving_review_count: 0 } } : r));
  assert.equal(branchProtectionOk(today), false);
  assert.equal(branchProtectionOk(rules.filter((r) => r.type !== 'required_status_checks')), false);
  assert.equal(branchProtectionOk(rules.filter((r) => r.type !== 'deletion')), false);
  assert.equal(branchProtectionOk([]), false);
});

test('governance label proof reads the guard line of the CI log', () => {
  assert.equal(guardApproved('2026-11-30T12:00:00Z guard: branch=claude/x papel=(nenhum) base=t head=h (aprovado)\n'), true);
  assert.equal(guardApproved('2026-11-30T12:00:00Z guard: branch=claude/x papel=(nenhum) base=t head=h\nguard: só entra … (aprovado)'), false);
});

test('the proof script activates nothing: no app.json write, no gh auth, no Keychain write, no settings', () => {
  assert.doesNotMatch(SRC, /writeFileSync|auth (logout|login|refresh)|add-generic-password|delete-generic-password|rulesets['"`]?\s*,\s*['"`]-X|MODE_ENV\]\s*=\s*['"]app['"];\s*process\.env/);
  assert.doesNotMatch(SRC, /process\.env\[MODE_ENV\]\s*=|process\.env\.GH_TOKEN\s*=/);
  assert.match(SRC, /never writes app\.json/);
  // Writes to the protected branch are attempted only after protection AND public visibility were verified.
  assert.match(SRC, /if \(protOk\) \{\n\s+const direct/);
});

test('the PAT scopes are checked before anything else; no PAT write (direct or through board.mjs) without a project-only PAT', () => {
  const scopeAt = SRC.indexOf('const patOk = patScopesOk(scopes)');
  assert.ok(scopeAt > 0 && scopeAt < SRC.indexOf('// 1. protections'));
  for (const m of SRC.matchAll(/api\('pat'/g)) assert.ok(SRC.lastIndexOf('if (patOk) {', m.index) > scopeAt, 'api(pat) outside an if (patOk) block');
  for (const m of SRC.matchAll(/board\.mjs', '(add|set|archive)'/g)) {
    const before = SRC.slice(Math.max(0, m.index - 300), m.index);
    assert.match(before, /patOk/, `board.mjs ${m[1]} not gated on patOk`);
  }
  assert.match(SRC, /\$\{branch\}-pat`\]\) api\('app', \['-X', 'DELETE'/);
  assert.match(SRC, /GIT_TERMINAL_PROMPT: '0'/);
});
