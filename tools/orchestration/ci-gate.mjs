#!/usr/bin/env node
// CI approval gate (docs/engineering/QUALITY_GATES.md §1): turns the ownership guard's --json result into one verdict, so a run
// that only lacks `governance:approved` keeps running the other gates and the aggregate job can say why the `CI` status failed.
//
//   node tools/orchestration/ci-gate.mjs guard <guard-exit-code> <guard-json-file>   → stdout: clean | approval | blocked
//
// clean:    exit 0 and no violation.
// approval: exit 1, at least one violation, every violation APPROVAL, and the run was not approved (the label run sees none).
// blocked:  anything else — FORBIDDEN, usage/dependency error (exit 2), unreadable or inconsistent output. Fails closed.
// Relies only on what guard.mjs --json already prints (it runs from the PR base): { approved, violations: [{ verdict }] }.
import { readFileSync } from 'node:fs';

export function classifyGuard(exitCode, output) {
  let report;
  try { report = JSON.parse(output); } catch { return 'blocked'; }
  const violations = Array.isArray(report?.violations) ? report.violations : null;
  if (!violations) return 'blocked';
  if (exitCode === 0) return violations.length === 0 ? 'clean' : 'blocked';
  if (exitCode !== 1 || violations.length === 0 || report.approved !== false) return 'blocked';
  return violations.every((v) => v?.verdict === 'APPROVAL') ? 'approval' : 'blocked';
}

function main(argv) {
  const [cmd, code, file] = argv;
  if (cmd !== 'guard' || !/^\d+$/.test(code ?? '') || !file) {
    console.error('usage: ci-gate.mjs guard <guard-exit-code> <guard-json-file>');
    return 2;
  }
  let output = '';
  try { output = readFileSync(file, 'utf8'); } catch { /* unreadable → blocked */ }
  const verdict = classifyGuard(Number(code), output);
  try {
    const r = JSON.parse(output);
    console.error(`guard: branch=${r.branch} role=${r.role ?? '(none)'} base=${r.base} head=${r.head} approved=${r.approved} fork=${r.fork}`);
    for (const v of r.violations ?? []) console.error(`  ${String(v.verdict).padEnd(9)} ${v.status} ${v.path} — ${v.reason}`);
  } catch { console.error('guard: no JSON report'); }
  console.log(verdict);
  return 0;
}

if (process.argv[1]?.endsWith('ci-gate.mjs')) process.exitCode = main(process.argv.slice(2));
