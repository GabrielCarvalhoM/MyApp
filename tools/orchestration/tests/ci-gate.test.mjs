import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { classifyGuard } from '../ci-gate.mjs';

const report = (violations, approved = false) => JSON.stringify({ branch: 'b', fork: false, role: 'INT', base: 't', head: 'h', approved, violations });
const v = (verdict) => ({ path: 'x', status: 'M', verdict, reason: 'r' });

test('clean only on exit 0 with no violation', () => {
  assert.equal(classifyGuard(0, report([])), 'clean');
  assert.equal(classifyGuard(0, report([], true)), 'clean');
  assert.equal(classifyGuard(0, report([v('APPROVAL')])), 'blocked');
});

test('approval only when every violation is APPROVAL in an unapproved run', () => {
  assert.equal(classifyGuard(1, report([v('APPROVAL'), v('APPROVAL')])), 'approval');
  assert.equal(classifyGuard(1, report([v('APPROVAL')], true)), 'blocked');
  assert.equal(classifyGuard(1, report([])), 'blocked');
});

test('FORBIDDEN, usage errors and unreadable output fail closed', () => {
  assert.equal(classifyGuard(1, report([v('APPROVAL'), v('FORBIDDEN')])), 'blocked');
  assert.equal(classifyGuard(1, report([v('FORBIDDEN')])), 'blocked');
  assert.equal(classifyGuard(1, report([v(undefined)])), 'blocked');
  assert.equal(classifyGuard(2, ''), 'blocked');
  assert.equal(classifyGuard(2, report([v('APPROVAL')])), 'blocked');
  assert.equal(classifyGuard(1, 'not json'), 'blocked');
  assert.equal(classifyGuard(0, '{}'), 'blocked');
  assert.equal(classifyGuard(1, JSON.stringify({ violations: [v('APPROVAL')] })), 'blocked'); // approved must be explicitly false
});

test('CLI prints the verdict and rejects bad usage', () => {
  const script = fileURLToPath(new URL('../ci-gate.mjs', import.meta.url));
  const dir = mkdtempSync(join(tmpdir(), 'ci-gate-'));
  const file = join(dir, 'guard.json');
  writeFileSync(file, report([v('APPROVAL')]));
  const ok = spawnSync(process.execPath, [script, 'guard', '1', file], { encoding: 'utf8' });
  assert.equal(ok.status, 0);
  assert.equal(ok.stdout.trim(), 'approval');
  const missing = spawnSync(process.execPath, [script, 'guard', '0', join(dir, 'none.json')], { encoding: 'utf8' });
  assert.equal(missing.stdout.trim(), 'blocked');
  assert.equal(spawnSync(process.execPath, [script, 'guard', 'x', file], { encoding: 'utf8' }).status, 2);
});
