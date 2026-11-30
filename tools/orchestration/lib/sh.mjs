// Small, explicit process helpers. Commands are run with an argument vector (never through a shell).
// With REPMILE_AGENT_IDENTITY=app, `gh` and `git` children run as the agents' GitHub App (lib/app-token.mjs, #29): the token goes
// in the child's environment, never in argv, so error messages below can quote the command safely. Without the flag: unchanged.
import { spawnSync } from 'node:child_process';
import { agentEnv, resolveBin } from './app-token.mjs';

// identity: 'board' marks an allow-listed Projects v2 call (lib/board.mjs only): it runs the real gh, never the app shim, and in
// app mode gets the board credential. Without the app flag the credentials are today's.
export function run(cmd, args, { cwd, allowFail = false, input, identity } = {}) {
  const env = agentEnv(cmd, args, process.env, { identity, input });
  let bin;
  try { bin = resolveBin(cmd, { identity }); } catch { throw new MissingDependency(cmd); }
  const r = spawnSync(bin, args, { cwd, encoding: 'utf8', input, maxBuffer: 64 * 1024 * 1024, ...(env ? { env } : {}) });
  if (r.error) {
    if (r.error.code === 'ENOENT') throw new MissingDependency(cmd);
    throw r.error;
  }
  if (r.status !== 0 && !allowFail) {
    const msg = (r.stderr || r.stdout || '').trim().split('\n').slice(-5).join('\n');
    throw new Error(`${cmd} ${args.join(' ')} → exit ${r.status}\n${msg}`);
  }
  return { code: r.status, out: (r.stdout ?? '').trim(), err: (r.stderr ?? '').trim() };
}

export class MissingDependency extends Error {
  constructor(cmd) {
    super(`dependência ausente: \`${cmd}\` não está instalado ou não está no PATH`);
    this.dependency = cmd;
  }
}

export const git = (args, opts) => run('git', args, opts);

export function repoRoot(cwd = process.cwd()) {
  return git(['rev-parse', '--show-toplevel'], { cwd }).out;
}

export function refExists(ref, cwd) {
  return git(['rev-parse', '--verify', '--quiet', `${ref}^{commit}`], { cwd, allowFail: true }).code === 0;
}

// The newest foundation/base tag (v1-abc-*) that is an ancestor of `head`.
export function baseTagFor(head, cwd, glob = 'v1-abc-*') {
  const r = git(['tag', '--list', glob, '--merged', head, '--sort=-creatordate'], { cwd, allowFail: true });
  return r.code === 0 ? r.out.split('\n').filter(Boolean)[0] ?? null : null;
}

export function ghJson(args, opts) {
  const r = run('gh', args, opts);
  return r.out ? JSON.parse(r.out) : null;
}
