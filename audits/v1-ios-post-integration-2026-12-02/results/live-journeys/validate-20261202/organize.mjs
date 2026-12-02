// usage: node organize.mjs <attDir> <outDir> <testNameRegex>
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
const [att, out, re] = process.argv.slice(2); const rx = new RegExp(re);
const m = JSON.parse(fs.readFileSync(path.join(att, 'manifest.json'), 'utf8'));
const idx = [];
for (const t of m) {
  const name = (t.testIdentifier || '').split('/').pop().replace(/\(\)$/, '');
  if (!rx.test(t.testIdentifier || '')) continue;
  const dir = path.join(out, name); fs.mkdirSync(dir, { recursive: true });
  const keepOb = process.env.KEEP_OB && new RegExp(process.env.KEEP_OB).test(name);
  const atts = [...t.attachments].filter(a => keepOb || !/^live · onboarding ·/.test(a.suggestedHumanReadableName)).filter(a => a.exportedFileName.endsWith('.png') && !/^(UI Snapshot|Synthesized Event|App UI hierarchy|Debug description)/.test(a.suggestedHumanReadableName)).sort((a, b) => a.timestamp - b.timestamp);
  atts.forEach((a, i) => {
    const human = a.suggestedHumanReadableName.replace(/_\d+_[0-9A-F-]{36}\.png$/, '').replace(/[\/:]/g, '-').replace(/\s+/g, '-').slice(0, 110);
    const f = `${String(i + 1).padStart(2, '0')}-${human}.png`;
    const dst = path.join(dir, f);
    execFileSync('sips', ['-Z', '800', path.join(att, a.exportedFileName), '--out', dst], { stdio: 'ignore' });
    idx.push(`${name}/${f}`);
  });
}
fs.writeFileSync(path.join(out, 'screenshots-index.txt'), idx.join('\n') + '\n');
console.log(idx.length, 'screenshots');
