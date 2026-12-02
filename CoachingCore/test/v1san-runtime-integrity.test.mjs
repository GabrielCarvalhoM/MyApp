// REPMILE V1 test-suite sanitization (2026-11-25): the integrity of the runtime in force, independent of the test suite around it.
//
// Every earlier record test asserts "nothing else changed in CoachingCore since <its base>", tests included, so each later line (even one that
// only adds a test) made it fail by design, and a successor had to be written (51 failures by 90452b8). This test checks what those records
// protect, by class, so that test-only work never needs another successor:
// - the RUNTIME is the bytes REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10 binds (#201, #202, QRE P2-2/P3-4; repointed from
//   I161-CLINICAL-ROUTES-AMENDMENT-9 (#161 C1/C3/C4 and #193), INTEGRATION-RECONCILIATION-3 (the branch brought up to the integration: the
//   runtime of AMENDMENT-8, the bundle relinked),
//   I161-REDFLAG-AMENDMENT-8, CCPPLAN2-RECHECK-AMENDMENT-7, CCPPLAN2-AMENDMENT-6, CCPD24-AMENDMENT-5,
//   CCP79-AMENDMENT-4, -3 and FIVE-ZONE-AMENDMENT-2 before it, as HISTORICAL_TEST_POLICY.md section 4 rule 1 requires): every consumed file byte-identical, no consumed file added or removed, the CoachingHost
//   production bundle the one recorded, the dependencies and lockfile unchanged;
// - every RECORD is its sealed bytes: the eleven records of the amendment chain and the three reconciliation records at their own commits, and
//   every record under v1/ as of 90452b8;
// - the verifier of the runtime in force fails ONLY on test infrastructure (test/**, scripts/suite-*.mjs, package.json's scripts), and each earlier
//   verifier only on that and on what the later amendments declare: every path it names (CoachingCore/, audits/ and ios/) is declared, and each
//   count of preserved files it reports is the expected one (AMENDMENT-10, QRE P3-2).
// A change of src/ or of a file the runtime reads fails here, as it should: it is an amendment, with its own record (HISTORICAL_TEST_POLICY.md).
// Successor of v1hr5r-successors.test.mjs tests 1 and 2 (test/HISTORICAL_TESTS.json), which assert that the record verifiers pass outright.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {spawnSync,execFileSync} from 'node:child_process';

const ROOT=path.resolve(import.meta.dirname,'../..');
const ANCHOR='90452b8';
const sha=f=>createHash('sha256').update(fs.readFileSync(path.join(ROOT,f))).digest('hex');
const git=(...a)=>execFileSync('git',a,{cwd:ROOT,encoding:'utf8',maxBuffer:1<<28});
const shaAt=(commit,f)=>createHash('sha256').update(execFileSync('git',['show',`${commit}:${f}`],{cwd:ROOT,maxBuffer:1<<28})).digest('hex');
const verify=script=>spawnSync(process.execPath,[path.join(ROOT,'CoachingCore/scripts',script),'--check'],{cwd:ROOT,encoding:'utf8'});
const REC=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/I161_HOLD_EXIT_AFTER_THE_PLAN_V1.json'),'utf8'));
const REC9=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json'),'utf8'));
const REC_R3=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/INTEGRATION_RECONCILIATION_3_V1.json'),'utf8'));
const REC8=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/I161_REDFLAG_BEFORE_WEEK1_V1.json'),'utf8'));
const REC7=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/CCPPLAN2_RECHECK_V1.json'),'utf8'));
const REC6=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json'),'utf8'));
const REC5=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json'),'utf8'));
const REC4=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/CCP79_ITEM6_AMENDMENT_V1.json'),'utf8'));
const REC3=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/CCP79_SAFETY_AMENDMENT_V1.json'),'utf8'));
const REC2=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/HR5_RUNNA_AMENDMENT_V1.json'),'utf8'));
/** Test infrastructure: what may change without touching the runtime. Nothing under src/, v1/, fixtures/, artifacts/ or the lockfile. */
const INFRA=f=>/^CoachingCore\/test\//.test(f)||/^CoachingCore\/scripts\/suite-[\w-]+\.mjs$/.test(f)||f==='CoachingCore/package.json';
/** The files the runtime reads, exactly as the amendment verifiers compute them (src/**.mjs and every data file they open by URL). */
function consumed(){
 const walk=d=>fs.readdirSync(path.join(ROOT,d),{withFileTypes:true}).flatMap(e=>e.isDirectory()?walk(d+'/'+e.name):[d+'/'+e.name]);
 const src=walk('CoachingCore/src').filter(f=>f.endsWith('.mjs')).sort(),data=new Set();
 for(const f of src)for(const m of fs.readFileSync(path.join(ROOT,f),'utf8').matchAll(/new URL\('([^']+)',import\.meta\.url\)/g))data.add(path.posix.normalize(path.posix.join(path.posix.dirname(f),m[1])));
 return [...src,...[...data].sort()];
}

test('the runtime in force is the bytes REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10 binds: every consumed file, nothing added or removed, the production bundle',()=>{
 assert.equal(REC.revision,'REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10');
 assert.equal(REC.supersedesForTheRuntime,REC9.revision,'it amends the runtime of AMENDMENT-9');
 assert.equal(REC.inForce?.revision,REC9.revision,'the record in force before it is AMENDMENT-9 itself');
 assert.equal(REC.inForce?.filesDigest,REC9.filesDigest,'and it bound the bytes of AMENDMENT-9');
 assert.equal(REC9.inForce?.revision,REC_R3.revision,'AMENDMENT-9 followed the reconciliation of AMENDMENT-8');
 assert.equal(REC_R3.filesDigest,REC8.filesDigest,'that reconciliation bound the bytes of AMENDMENT-8');
 assert.equal(REC.fileCount,Object.keys(REC.files).length);
 assert.equal(REC.filesDigest,createHash('sha256').update(JSON.stringify(REC.files)).digest('hex'),'the record is internally consistent');
 const changed=Object.entries(REC.files).filter(([f,h])=>!fs.existsSync(path.join(ROOT,f))||sha(f)!==h).map(([f])=>f);
 assert.deepEqual(changed,[],'every file the runtime reads is the bound bytes');
 assert.deepEqual([...consumed()].sort(),Object.keys(REC.files).sort(),'the runtime reads exactly the bound files');
 assert.equal(sha(REC.bundle.file),REC.bundle.sha256,'the CoachingHost production bundle is the recorded one');
});
test('dependencies are unchanged: package.json differs from 90452b8 at most in its scripts, and the lockfile is byte-identical',()=>{
 const now=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/package.json'),'utf8')),was=JSON.parse(git('show',`${ANCHOR}:CoachingCore/package.json`));
 const {scripts:_a,...a}=now,{scripts:_b,...b}=was;assert.deepEqual(a,b);
 for(const k of Object.keys(was.scripts))if(k!=='test')assert.equal(now.scripts[k],was.scripts[k],'an earlier script is kept as it was: '+k);
 assert.equal(sha('CoachingCore/package-lock.json'),shaAt(ANCHOR,'CoachingCore/package-lock.json'));
});
test('every record is its sealed bytes: the amendment chain at its own commits, and every record under v1/ as of 90452b8',()=>{
 for(const [f,c] of [['CoachingCore/v1/FINAL_RELEASE_FREEZE_V1.json','6482749'],['CoachingCore/v1/FIVE_ZONE_AMENDMENT_V1.json','bec39c5'],['CoachingCore/v1/HR5_RUNNA_AMENDMENT_V1.json','9a88521'],['CoachingCore/v1/CCP79_SAFETY_AMENDMENT_V1.json','e7c35b6'],['CoachingCore/v1/CCP79_ITEM6_AMENDMENT_V1.json','3abf413'],['CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json','36ee961'],['CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json','74c27c4'],['CoachingCore/v1/CCPPLAN2_RECHECK_V1.json','0fc9a04'],['CoachingCore/v1/I161_REDFLAG_BEFORE_WEEK1_V1.json','1d19b7f'],['CoachingCore/v1/INTEGRATION_RECONCILIATION_1_V1.json','d4c619c'],['CoachingCore/v1/INTEGRATION_RECONCILIATION_2_V1.json','89c0d41'],['CoachingCore/v1/INTEGRATION_RECONCILIATION_3_V1.json','c6287ff'],['CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json','b998d03'],['CoachingCore/v1/I161_HOLD_EXIT_AFTER_THE_PLAN_V1.json','08ac481']])
  assert.equal(sha(f),shaAt(c,f),f+' is the bytes of '+c);
 const at=git('ls-tree','--name-only',`${ANCHOR}:CoachingCore/v1`).split('\n').filter(f=>f.endsWith('.json'));
 assert.ok(at.length>=24);
 for(const n of at){const f='CoachingCore/v1/'+n;assert.ok(fs.existsSync(path.join(ROOT,f)),f+' is kept');assert.equal(sha(f),shaAt(ANCHOR,f),f+' is not rewritten');}
});
test('successor of v1hr5r-successors.test.mjs (the verifier of the runtime in force, amendment-10, passes): it fails, if at all, only because test infrastructure was added or changed',()=>{
 const r=verify('v1-i161-hold-exit-amendment.mjs');
 if(r.status===0){assert.match(r.stdout,/REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10: 91\/91 consumed files byte-identical/);return;}
 const lines=r.stderr.split('\n').filter(Boolean);assert.ok(lines.length>0);
 for(const l of lines){
  assert.match(l,/^(CHANGED and not declared|UNTRACKED): /,'only the "nothing else changed" step may fail: '+l);
  const named=l.replace(/^[A-Z ]+(and not declared)?: /,'').split(', ').map(s=>s.trim()).filter(Boolean);
  assert.ok(named.length>0&&named.every(INFRA),'a file that is not test infrastructure: '+named.filter(f=>!INFRA(f)).join(', '));
 }
});
// QRE P3-2 (AMENDMENT-10): the count of preserved files each earlier verifier reports when it fails that step, pinned: a later change that touches
// one more bound file makes this test fail until the count is updated with the amendment that declares it.
const PRESERVED={
 'v1-integration-reconciliation-3.mjs':'REPMILE-COACHINGCORE-V1-I161-REDFLAG-AMENDMENT-8: 90/91 of its bound files byte-identical',
 'v1-integration-reconciliation-2.mjs':'REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5: 87/91 of its bound files byte-identical',
 'v1-integration-reconciliation-1.mjs':'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4: 81/91 of its bound files byte-identical',
 'v1-ccpplan2-amendment.mjs':'REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5: 87/88 of its other bound files byte-identical',
 'v1-ccpd24-amendment.mjs':'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4: 81/83 of its other bound files byte-identical',
 'v1-ccp79-item6-amendment.mjs':'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-3: 81/90 of its other bound files byte-identical',
 'v1-ccp79-amendment.mjs':'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-2: 80/87 of its other bound files byte-identical',
 'v1-hr5-runna-amendment.mjs':'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-1: 76/85 of its other bound files byte-identical',
 'v1-five-zone-amendment.mjs':'REPMILE-COACHINGCORE-V1-FINAL-RELEASE-FREEZE: 73/86 of its other bound files byte-identical',
 'v1-final-release-freeze.mjs':'REPMILE-COACHINGCORE-V1-RC-1: 73/85 of its other bound files byte-identical',
};
test('successor of v1hr5r-successors.test.mjs (amendment-9, integration-reconciliation-3, amendments 8, 7, 6 and 5, integration-reconciliations 2 and 1, amendments 4, 3 and 2, AMENDMENT-1 and the original freeze fail only on what the later amendments and reconciliations declare, with the expected preserved counts): the same, with test infrastructure allowed',()=>{
 // The ios/ files a verifier may name: the bundle entry the record in force links, and the shared projections the reconciliations relinked.
 const IOS=[REC.bundle.entry,...REC_R3.relinked.map(x=>x.file)];
 assert.deepEqual(IOS,['ios/Packages/CoachingHost/facade/entry.mjs','ios/Packages/CoachingPresentation/Facade/app-projections.mjs']);
 const DECLARED10=[...REC.amended.map(a=>a.file),...Object.keys(REC.amendedTests),...REC.added,'CoachingCore/v1/I161_HOLD_EXIT_AFTER_THE_PLAN_V1.json',...IOS];
 const DECLARED9=[...DECLARED10,...REC9.amended.map(a=>a.file),...Object.keys(REC9.amendedTests),...REC9.added,'CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json'];
 const DECLARED_R3=[...DECLARED9,...REC_R3.amended.map(a=>a.file),...Object.keys(REC_R3.amendedTests),...REC_R3.added,...REC_R3.carried,'CoachingCore/v1/INTEGRATION_RECONCILIATION_3_V1.json'];
 const DECLARED8=[...DECLARED_R3,...REC8.amended.map(a=>a.file),...Object.keys(REC8.amendedTests),...REC8.added,'CoachingCore/v1/I161_REDFLAG_BEFORE_WEEK1_V1.json'];
 const DECLARED7=[...DECLARED8,...REC7.amended.map(a=>a.file),...Object.keys(REC7.amendedTests),...REC7.added,'CoachingCore/v1/CCPPLAN2_RECHECK_V1.json'];
 const DECLARED6=[...DECLARED7,...REC6.amended.map(a=>a.file),...Object.keys(REC6.amendedTests),...REC6.added,'CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json'];
 const DECLARED5=[...DECLARED6,...REC5.amended.map(a=>a.file),...Object.keys(REC5.amendedTests),...REC5.added,'CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json'];
 const DECLARED4=[...DECLARED5,...REC4.amended.map(a=>a.file),...Object.keys(REC4.amendedTests),...REC4.added,'CoachingCore/v1/CCP79_ITEM6_AMENDMENT_V1.json'];
 const DECLARED3=[...DECLARED4,...REC3.amended.map(a=>a.file),...Object.keys(REC3.amendedTests),...REC3.added,'CoachingCore/v1/CCP79_SAFETY_AMENDMENT_V1.json'];
 const DECLARED=[...DECLARED3,...REC2.amended.map(a=>a.file),...Object.keys(REC2.amendedTests),...REC2.added,...REC2.addedConsumed,...REC2.noLongerConsumed,'CoachingCore/v1/HR5_RUNNA_AMENDMENT_V1.json'];
 const first=JSON.parse(fs.readFileSync(path.join(ROOT,'CoachingCore/v1/FIVE_ZONE_AMENDMENT_V1.json'),'utf8'));
 for(const script of ['v1-i161-clinical-routes-amendment.mjs','v1-integration-reconciliation-3.mjs','v1-i161-amendment.mjs','v1-integration-reconciliation-2.mjs','v1-integration-reconciliation-1.mjs','v1-ccpplan2-recheck-amendment.mjs','v1-ccpplan2-amendment.mjs','v1-ccpd24-amendment.mjs','v1-ccp79-item6-amendment.mjs','v1-ccp79-amendment.mjs','v1-hr5-runna-amendment.mjs','v1-five-zone-amendment.mjs','v1-final-release-freeze.mjs']){
  const r=verify(script);assert.notEqual(r.status,0,script+' must not pass over the amended bytes');
  const allowed=new Set(script==='v1-final-release-freeze.mjs'?[...DECLARED,'CoachingCore/src/v1-run-calibration.mjs','CoachingCore/v1/FIVE_ZONE_AMENDMENT_V1.json',...first.addedConsumed,...first.added]:script==='v1-i161-clinical-routes-amendment.mjs'?DECLARED10:script==='v1-integration-reconciliation-3.mjs'?DECLARED9:script==='v1-i161-amendment.mjs'?DECLARED_R3:script==='v1-integration-reconciliation-2.mjs'?DECLARED6:script==='v1-integration-reconciliation-1.mjs'?DECLARED5:script==='v1-ccpplan2-recheck-amendment.mjs'?DECLARED8:script==='v1-ccpplan2-amendment.mjs'?DECLARED7:script==='v1-ccpd24-amendment.mjs'?DECLARED6:script==='v1-ccp79-item6-amendment.mjs'?DECLARED5:script==='v1-ccp79-amendment.mjs'?DECLARED4:script==='v1-hr5-runna-amendment.mjs'?DECLARED3:DECLARED);
  const lines=r.stderr.split('\n').filter(Boolean),counts=lines.filter(l=>/\d+\/\d+ of its (other )?bound files byte-identical/.test(l));
  assert.deepEqual(counts.map(l=>l.replace(/;.*$/,'')),PRESERVED[script]?[PRESERVED[script]]:[],script+': the preserved-file count is the expected one');
  for(const l of lines){
   const named=[...l.matchAll(/CoachingCore\/[\w./-]+|audits\/[\w./-]+|ios\/[\w./-]+/g)].map(m=>m[0].replace(/[,.;]$/,''));
   assert.ok(named.every(f=>allowed.has(f)||INFRA(f)),script+': an undeclared file in: '+l);
   assert.ok(/RC-1|CHANGED and not declared|bundle module not the bound source|bundle asset differs|NOT byte-identical|NOT BOUND|UNTRACKED|CONSUMED and not declared|other bound files byte-identical|not in the amended bundle|five-zone values|diff is not the recorded|bundle is not the one|enabling state|of its bound files byte-identical|bundle modules that differ from the recorded bundle|a CoachingCore module differs from the recorded bundle/.test(l),script+': an unexpected kind of failure: '+l);
  }
 }
});
