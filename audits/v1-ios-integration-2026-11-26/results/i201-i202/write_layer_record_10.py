# #201, #202, QRE P2-2/P3-4 (2026-12-02, PR #166): writes
# audits/v1-ios-integration-2026-11-26/results/i201-i202/HISTORICAL_LAYER_RECORD_10.json (REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-10),
# the record of the historical layer after REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10 repointed v1san-runtime-integrity.test.mjs
# (HISTORICAL_TEST_POLICY.md section 4 rule 1; test 5 tightened, QRE P3-2) and the manifest's successor titles followed it.
# A copy of audits/v1-ios-integration-2026-11-26/results/i161-c1-i193/write_layer_record_9.py (kept unchanged) with only the output, the
# revision and its description changed: the same core, the same successor and dependency discovery. The record is committed ALONE, once, and
# never modified (suite-manifest.mjs's layerRecordErrors() proves it from git's history).
#   python3 -I audits/v1-ios-integration-2026-11-26/results/i201-i202/write_layer_record_10.py
import hashlib, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
OUT = os.path.join(HERE, 'HISTORICAL_LAYER_RECORD_10.json')
if os.path.exists(OUT):
    sys.exit('the record exists; a change to the layer is a new record file (a new version), never a rewrite')
os.chdir(ROOT)
m = json.load(open('CoachingCore/test/HISTORICAL_TESTS.json'))
core = ['CoachingCore/test/HISTORICAL_TESTS.json', 'CoachingCore/package.json', 'CoachingCore/scripts/suite-active.mjs',
        'CoachingCore/scripts/suite-historical.mjs', 'CoachingCore/scripts/suite-manifest.mjs', 'CoachingCore/test/v1san-record.test.mjs']
succ = sorted({'CoachingCore/test/' + x['file'] for e in m['entries'] for x in [e['successor'], *e['alsoCoveredBy']]})
# Everything the successors (and the record test) import outside src/ (the runtime, bound by FIVE-ZONE-AMENDMENT-2 through
# v1san-runtime-integrity), transitively, and every CoachingCore verifier script they name.
seen, todo, scripts = set(), list(succ) + ['CoachingCore/test/v1san-record.test.mjs'], set()
while todo:
    f = todo.pop()
    if f in seen or not os.path.exists(f):
        continue
    seen.add(f)
    src = open(f, encoding='utf8').read()
    for spec in re.findall(r"""(?:from\s*|import\s*\(\s*)['"](\.{1,2}/[^'"]+)['"]""", src):
        t = os.path.normpath(os.path.join(os.path.dirname(f), spec))
        if not t.startswith('CoachingCore/src/'):
            todo.append(t)
    for s in re.findall(r"""['"]([\w-]+\.mjs)['"]""", src):
        p = 'CoachingCore/scripts/' + s
        if os.path.exists(p):
            scripts.add(p)
deps = sorted((seen | scripts) - set(succ) - set(core))
sha = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest()
bound = {f: sha(f) for f in sorted(set(core + succ + deps))}
rec = {
    'revision': "REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-10",
    'supersedes': "REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-9 (audits/v1-ios-integration-2026-11-26/results/i161-c1-i193/HISTORICAL_LAYER_RECORD_9.json, kept unchanged as history; -8R, -8, -5R and -4R too)",
    'kind': "TEST_INFRASTRUCTURE_RECORD (no runtime byte; the runtime is bound by REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10)",
    'change': "#201, #202, QRE P2-2/P3-4 (PR #166): v1san-runtime-integrity.test.mjs repointed to REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10 (its class-based checks kept; the I161-CLINICAL-ROUTES-AMENDMENT-9 verifier joins the earlier ones; test 5 tightened per QRE P3-2: the preserved-file count each earlier verifier reports is pinned, and ios/ paths it names must be declared); the manifest names the new titles of its successors (no entry added or removed); suite-manifest.mjs names this record",
    'rule': 'written by exactly one commit and never modified; a change to the layer is a new record file',
    'policy': 'audits/v1-test-suite-sanitization-2026-11-25/HISTORICAL_TEST_POLICY.md',
    'base': '90452b8',
    'historicalEntries': len(m['entries']),
    'core': core, 'successorFiles': succ, 'dependencies': deps,
    'files': bound,
    'filesDigest': hashlib.sha256(json.dumps(bound, sort_keys=True, separators=(',', ':')).encode()).hexdigest(),
}
open(OUT, 'w').write(json.dumps(rec, indent=1) + '\n')
print(f'{len(bound)} files bound: {len(core)} core, {len(succ)} successor files, {len(deps)} dependencies')
