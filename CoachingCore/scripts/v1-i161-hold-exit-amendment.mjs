// REPMILE CoachingCore V1 #201 (SSCTR-I161-R2 C7 = QRE P1-1), #202 (SSCTR-I161-R2 C3b = QRE P2-1), QRE P2-2, QRE P3-4 and SSCTR-I161-R2 C3a (safety,
// fail closed; no new clinical rule): a clinical hold that stands after the plan's last day is released only by a readiness declaration, recorded
// after the end with nothing planned (the new plan applies the floor after a clinical hold); every clinical route outside the plan records the
// session reports the review carries; a clinical break sent without a screen outside the plan is kept; an integrity refusal keeps its own reason.
// The verifier of REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10, the successor of REPMILE-COACHINGCORE-V1-I161-CLINICAL-ROUTES-AMENDMENT-9, in the
// same controlled track, versioned BESIDE the earlier records (it rewrites none). A copy of scripts/v1-i161-clinical-routes-amendment.mjs with the
// chain, the base and the declarations of this amendment; the runtime in force before it is AMENDMENT-9's own (no reconciliation in between), and
// the record states the correction of AMENDMENT-9's `change` wording (SSCTR-I161-R2 C3a) without rewriting it.
// Narrative fields come from audits/v1-ios-integration-2026-11-26/results/i201-i202/AMENDMENT_INPUTS.json.
//   node CoachingCore/scripts/v1-i161-hold-exit-amendment.mjs --write --commit <HEAD sha> | --check
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath,pathToFileURL} from 'node:url';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..','..');
const REVISION='REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10',RECORD='CoachingCore/v1/I161_HOLD_EXIT_AFTER_THE_PLAN_V1.json';
const CHAIN=[
 {record:'CoachingCore/v1/FINAL_RELEASE_FREEZE_V1.json',recordCommit:'6482749',revision:'REPMILE-COACHINGCORE-V1-FINAL-RELEASE-FREEZE'},
 {record:'CoachingCore/v1/FIVE_ZONE_AMENDMENT_V1.json',recordCommit:'bec39c5',revision:'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-1'},
 {record:'CoachingCore/v1/HR5_RUNNA_AMENDMENT_V1.json',recordCommit:'9a88521',revision:'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-2'},
 {record:'CoachingCore/v1/CCP79_SAFETY_AMENDMENT_V1.json',recordCommit:'e7c35b6',revision:'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-3'},
 {record:'CoachingCore/v1/CCP79_ITEM6_AMENDMENT_V1.json',recordCommit:'3abf413',revision:'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4'},
 {record:'CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json',recordCommit:'36ee961',revision:'REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5'},
 {record:'CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json',recordCommit:'74c27c4',revision:'REPMILE-COACHINGCORE-V1-CCPPLAN2-AMENDMENT-6'},
 {record:'CoachingCore/v1/CCPPLAN2_RECHECK_V1.json',recordCommit:'0fc9a04',revision:'REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7'},
 {record:'CoachingCore/v1/I161_REDFLAG_BEFORE_WEEK1_V1.json',recordCommit:'1d19b7f',revision:'REPMILE-COACHINGCORE-V1-I161-REDFLAG-AMENDMENT-8'},
 {record:'CoachingCore/v1/INTEGRATION_RECONCILIATION_1_V1.json',recordCommit:'d4c619c',revision:'REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-1'},
 {record:'CoachingCore/v1/INTEGRATION_RECONCILIATION_2_V1.json',recordCommit:'89c0d41',revision:'REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-2'},
 {record:'CoachingCore/v1/INTEGRATION_RECONCILIATION_3_V1.json',recordCommit:'c6287ff',revision:'REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-3'},
 {record:'CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json',recordCommit:'b998d03',revision:'REPMILE-COACHINGCORE-V1-I161-CLINICAL-ROUTES-AMENDMENT-9'}];
// The runtime in force before this amendment: AMENDMENT-9's bytes and bundle (no reconciliation since; PRIOR and IN_FORCE are the same record).
const PRIOR=CHAIN[12],IN_FORCE=CHAIN[12];
const BASE='4f680e0',MISSION='audits/v1-ios-integration-2026-11-26/results/i201-i202',INPUTS=MISSION+'/AMENDMENT_INPUTS.json';
const HOST='ios/Packages/CoachingHost',RES=HOST+'/Sources/CoachingHost/Resources';
const AMENDED={
 'CoachingCore/src/r6-adaptation.mjs':{items:['201','202','QRE P2-2','QRE P3-4','161 C3a'],change:'evaluateProgram (#201, SSCTR-I161-R2 C7): a well-formed readiness declaration whose only fault is that it comes after the plan last day, with a clinical hold on record (the record, the reference state continuation, or a clinical-cause break no return applied), passes the readiness restart own checks (readinessChecks, moved unchanged out of readinessRestart: its signs, every answer, the hold it names, a screen answered today after the latest hold, a sport declared ready) and is then recorded (READINESS_DECLARED bound to the holds; KEEP, action READINESS_RESTART, no proposal) with nothing planned on the ended plan; the new plan (restartIntake, unchanged) reads it and applies the floor after a clinical hold (C-Q08-2). A failed check keeps the hold; without a hold it is the chronology HOLD as before; before week 1 nothing changes. A declaration recorded after this plan last day does not make the plan behind the record. (#202, SSCTR-I161-R2 C3b) The warning-sign route and the clinical-break route outside the plan record the session reports the review carries (recordedFacts), as the flag and guard routes and every route on a day of the plan do. (QRE P2-2) A review outside the plan without a current screen keeps the break it declares with the chronology HOLD. (QRE P3-4) Outside the plan an integrity refusal of the guard keeps its own reason; the clinicalRoute documentation names the substitution with pain. No new clinical rule.'},
};
const AMENDED_TESTS={
 'CoachingCore/test/v1san-runtime-integrity.test.mjs':'pointed at REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10, keeping its class-based checks (HISTORICAL_TEST_POLICY section 4 rule 1); test 5 tightened (QRE P3-2): each earlier verifier\'s preserved-file count is the expected one, and ios/ paths are read',
 'CoachingCore/test/HISTORICAL_TESTS.json':'only the titles of the repointed runtime-integrity tests its entries name as successors (no entry added)',
 'CoachingCore/scripts/suite-manifest.mjs':'LAYER_RECORD names the new historical-layer record version (REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-10)',
 'CoachingCore/test/v1i161c-clinical-routes-outside-the-plan.test.mjs':'AMENDMENT-9 test extended (#202, QRE P2-2): actualLedger parity with a day of the plan, and a clinical break sent without a screen',
};
const ADDED=['CoachingCore/scripts/v1-i161-hold-exit-amendment.mjs','CoachingCore/test/v1i161d-hold-exit-after-the-plan.test.mjs'];
// SSCTR-I161-R2 C3a: AMENDMENT-9's `change` says the hold persists "until a readiness declaration on a day of the plan" and that "no session report
// comes from such a review"; the flag and guard routes did record them, and since this amendment every route does and a declaration after the plan
// releases too. Corrected here, beside it (a record is never rewritten).
const CORRECTS={revision:'REPMILE-COACHINGCORE-V1-I161-CLINICAL-ROUTES-AMENDMENT-9',record:'CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json',field:'amended[CoachingCore/src/r6-adaptation.mjs].change',
 was:'persist until a readiness declaration on a day of the plan releases the hold; no session report comes from such a review',
 now:'persist until a readiness declaration releases the hold (on a day of the plan, or, since AMENDMENT-10, recorded after the plan last day with nothing planned); the session reports such a review carries are recorded on every clinical route (at AMENDMENT-9 the flag and guard routes recorded them and the sign and break routes did not; since AMENDMENT-10 all four do)',
 by:'SSCTR-I161-R2 condition C3a (audits/v1-ios-integration-2026-11-26/results/i161-exit/SSCTR_RULING_C5.md, commit 4d3c1cc; QRE P2-1 on PR #166)'};
const sha=f=>createHash('sha256').update(fs.readFileSync(path.join(ROOT,f))).digest('hex');
const shaText=t=>createHash('sha256').update(t).digest('hex');
const git=(...a)=>execFileSync('git',a,{cwd:ROOT,encoding:'utf8',maxBuffer:1<<26});
const walk=d=>fs.readdirSync(path.join(ROOT,d),{withFileTypes:true}).flatMap(e=>e.isDirectory()?walk(d+'/'+e.name):[d+'/'+e.name]);
function consumed(){
 const src=walk('CoachingCore/src').filter(f=>f.endsWith('.mjs')).sort(),data=new Set();
 for(const f of src)for(const m of fs.readFileSync(path.join(ROOT,f),'utf8').matchAll(/new URL\('([^']+)',import\.meta\.url\)/g))data.add(path.posix.normalize(path.posix.join(path.posix.dirname(f),m[1])));
 return [...src,...[...data].sort()];
}
function bundleOf(list){
 const bm=JSON.parse(fs.readFileSync(path.join(ROOT,RES,'build-manifest.json'),'utf8')),am=JSON.parse(fs.readFileSync(path.join(ROOT,RES,'assets-manifest.json'),'utf8'));
 const bad=[],js=sha(RES+'/coachinghost.js');
 if(js!==bm.bundle.sha256)bad.push('the production bundle bytes are not its build manifest\'s');
 const core=bm.modules.filter(m=>m.file.startsWith('CoachingCore/'));
 for(const m of core)if(!list.includes(m.file)||sha(m.file)!==m.sha256)bad.push('production bundle module not the bound source: '+m.file);
 const inBundle=new Set(core.map(m=>m.file));
 for(const f of Object.keys(AMENDED))if(!inBundle.has(f))bad.push('an amended file is not in the production bundle: '+f);
 for(const a of am)if(!list.includes(a.key)||sha(a.key)!==a.sha256||sha(RES+'/assets/'+a.file)!==a.sha256)bad.push('production bundle asset differs from the bound data file: '+a.key);
 if(bm.exportGate?.mismatches!==0)bad.push('export gate mismatches');
 const pin=fs.readFileSync(path.join(ROOT,HOST,'Sources/CoachingHost/BundlePin.swift'),'utf8');
 if(!pin.includes(`"${js}"`))bad.push('BundlePin.swift does not pin the production bundle');
 return {bad,info:{file:RES+'/coachinghost.js',sha256:js,bytes:bm.bundle.bytes,modules:bm.modules.length,coachingCoreModules:core.length,assets:am.length,
  assetsManifestSha256:sha(RES+'/assets-manifest.json'),buildManifestSha256:sha(RES+'/build-manifest.json'),entry:bm.entry,exportGate:bm.exportGate,pin:HOST+'/Sources/CoachingHost/BundlePin.swift'}};
}
async function checks(){
 const out=[],bad=[];
 for(const R of CHAIN){const t=git('show',`${R.recordCommit}:${R.record}`);(shaText(t)===sha(R.record)?out:bad).push(`${R.revision}: its record is byte-identical to ${R.recordCommit} (not rewritten)`);}
 const prior=JSON.parse(git('show',`${PRIOR.recordCommit}:${PRIOR.record}`)),amended=Object.keys(AMENDED);
 const others=Object.entries(prior.files).filter(([f])=>!amended.includes(f)),same=others.filter(([f,h])=>fs.existsSync(path.join(ROOT,f))&&sha(f)===h).length;
 (same===others.length?out:bad).push(`${PRIOR.revision}: ${same}/${others.length} of its other bound files byte-identical; ${amended.length} declared amendments`);
 const inForce=JSON.parse(git('show',`${IN_FORCE.recordCommit}:${IN_FORCE.record}`));
 (IN_FORCE===PRIOR&&inForce.revision===PRIOR.revision&&inForce.filesDigest===prior.filesDigest&&inForce.fileCount===Object.keys(prior.files).length?out:bad).push(`${IN_FORCE.revision}: the runtime in force before this amendment (filesDigest ${String(prior.filesDigest).slice(0,12)}, ${prior.fileCount} files); its bundle ${String(inForce.bundle?.sha256).slice(0,16)}`);
 {const was=prior.amended.find(x=>x.file==='CoachingCore/src/r6-adaptation.mjs');
  (was?.change?.includes(CORRECTS.was)?out:bad).push(`${CORRECTS.revision}: its change field says "${CORRECTS.was}", which this record corrects`);}
 const diffs={};
 for(const f of amended){
  const was=prior.files[f],now=sha(f),before=git('show',`${BASE}:${f}`);
  (was&&was!==now&&shaText(before)===was?out:bad).push(`${f}: amended (bound ${String(was).slice(0,12)}, now ${now.slice(0,12)})`);
  diffs[f]=git('diff','--no-color','-U0',BASE,'--',f).split('\n').filter(l=>/^[+-]/.test(l)&&!/^(\+\+\+|---) /.test(l)).join('\n');
 }
 const changed=git('diff','--name-only',BASE,'--','CoachingCore').split('\n').filter(Boolean),declared=[...amended,...Object.keys(AMENDED_TESTS),...ADDED,RECORD];
 const undeclared=changed.filter(f=>!declared.includes(f));
 (undeclared.length?bad:out).push(undeclared.length?'CHANGED and not declared: '+undeclared.join(', '):`nothing else changed in CoachingCore since ${BASE} (${changed.length} files)`);
 const untracked=git('ls-files','--others','--exclude-standard','--','CoachingCore').split('\n').filter(Boolean);
 (untracked.length?bad:out).push(untracked.length?'UNTRACKED: '+untracked.join(', '):'no untracked file in CoachingCore');
 const list=consumed(),missing=list.filter(f=>!fs.existsSync(path.join(ROOT,f)));(missing.length?bad:out).push(missing.length?'MISSING: '+missing.join(', '):`every file the runtime reads is present (${list.length})`);
 const extra=list.filter(f=>!Object.hasOwn(prior.files,f)),gone=Object.keys(prior.files).filter(f=>!list.includes(f));
 (extra.length||gone.length?bad:out).push(extra.length||gone.length?`CONSUMED and not declared: +${extra.join(', +')} -${gone.join(', -')}`:`the runtime reads exactly the ${list.length} files ${PRIOR.revision} binds`);
 const Z=await import(pathToFileURL(path.join(ROOT,'CoachingCore/src/v1-heart-rate-zones.mjs')).href);
 (Z.HR5_FILE_SHA256===Z.HR5_SHA256?out:bad).push(`five-zone values revision 2 are the pinned bytes (${String(Z.HR5_SHA256).slice(0,12)})`);
 const auth=Z.fiveZoneAuthority();(auth.approved===JSON.parse(git('show',`${CHAIN[2].recordCommit}:${CHAIN[2].record}`)).enabling?.approved?out:bad).push(`V1X-RUN-HR-FIVE-ZONE enabling state unchanged (${auth.approved?'ENABLED':'NOT ENABLED'})`);
 const b=bundleOf(list);if(b.bad.length)bad.push(...b.bad);else out.push(`production bundle ${b.info.sha256.slice(0,16)}: ${b.info.coachingCoreModules} CoachingCore modules equal to the bound sources, ${b.info.assets} assets equal to the bound data files, pinned in BundlePin.swift`);
 return {out,bad,list,bundle:b.info,diffs,prior,inForce};
}
const mode=process.argv[2],arg=k=>{const i=process.argv.indexOf(k);return i>0?process.argv[i+1]:null;};
if(mode!=='--write'&&mode!=='--check'){console.error('usage: --write --commit <sha> | --check');process.exit(2);}
const c=await checks();if(c.bad.length){for(const l of c.bad)console.error(l);process.exit(1);}
if(mode==='--write'){
 const commit=arg('--commit');if(!commit||commit.length<7)throw new Error('--commit <sha> is required');
 if(fs.existsSync(path.join(ROOT,RECORD))){console.error('the record exists: it is written once and never rewritten');process.exit(1);}
 const head=git('rev-parse','HEAD').trim(),dirty=git('status','--porcelain','--','CoachingCore',HOST).split('\n').filter(Boolean);
 if(!head.startsWith(commit)){console.error('--commit must be HEAD ('+head+')');process.exit(1);}
 if(dirty.length){console.error('CoachingCore or CoachingHost has uncommitted changes: '+dirty.join(', '));process.exit(1);}
 const files=Object.fromEntries(c.list.map(f=>[f,sha(f)])),inputs=JSON.parse(fs.readFileSync(path.join(ROOT,INPUTS),'utf8'));
 const rec={revision:REVISION,kind:'VERSIONED_AMENDMENT_BESIDE_THE_ORIGINAL_FREEZE_THE_NINE_AMENDMENTS_AND_THE_THREE_RECONCILIATIONS',supersedesForTheRuntime:PRIOR.revision,
  chain:CHAIN.map(R=>({revision:R.revision,record:R.record,recordCommit:R.recordCommit,recordSha256:sha(R.record)})),
  prior:{revision:PRIOR.revision,filesDigest:c.prior.filesDigest,fileCount:c.prior.fileCount,bundleSha256:c.prior.bundle?.sha256??null},
  inForce:{revision:IN_FORCE.revision,record:IN_FORCE.record,recordCommit:IN_FORCE.recordCommit,filesDigest:c.inForce.filesDigest,bundleSha256:c.inForce.bundle?.sha256??null},
  commit:head,base:BASE,amended:Object.entries(AMENDED).map(([file,a])=>({file,bound:c.prior.files[file],now:files[file],...a,diffSha256:shaText(c.diffs[file]),diffLines:c.diffs[file].split('\n').length})),
  amendedTests:AMENDED_TESTS,added:ADDED,corrects:CORRECTS,preserved:c.out,bundle:c.bundle,...inputs,
  files,fileCount:c.list.length,filesDigest:createHash('sha256').update(JSON.stringify(files)).digest('hex')};
 fs.writeFileSync(path.join(ROOT,RECORD),JSON.stringify(rec,null,1)+'\n');console.log(`${REVISION}: written, ${c.list.length} files bound, production bundle ${c.bundle.sha256.slice(0,16)}`);
}else{
 if(!fs.existsSync(path.join(ROOT,RECORD))){console.error('no record');process.exit(1);}
 const rec=JSON.parse(fs.readFileSync(path.join(ROOT,RECORD),'utf8'));
 if(rec.revision!==REVISION||rec.fileCount!==Object.keys(rec.files).length||rec.filesDigest!==createHash('sha256').update(JSON.stringify(rec.files)).digest('hex')){console.error('the record\'s revision, fileCount or filesDigest does not match its files');process.exit(1);}
 const diff=Object.entries(rec.files).filter(([f,h])=>!fs.existsSync(path.join(ROOT,f))||sha(f)!==h).map(([f])=>f),extra=c.list.filter(f=>!Object.hasOwn(rec.files,f));
 if(diff.length||extra.length){console.error((diff.length?'NOT byte-identical: '+diff.join(', '):'')+(extra.length?' NOT BOUND: '+extra.join(', '):''));process.exit(1);}
 for(const a of rec.amended)if(shaText(c.diffs[a.file])!==a.diffSha256){console.error('an amended file\'s diff is not the recorded one: '+a.file);process.exit(1);}
 if(rec.bundle?.sha256!==c.bundle.sha256){console.error('the production bundle is not the one the record binds');process.exit(1);}
 for(const l of c.out)console.log(l);console.log(`${REVISION}: ${rec.fileCount}/${rec.fileCount} consumed files byte-identical; production bundle ${rec.bundle.sha256.slice(0,16)} as recorded; ${rec.amended.length} amended files over ${PRIOR.revision}, their diffs as recorded`);
}
