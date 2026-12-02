// REPMILE CoachingCore V1 CCP-PLAN-2 phase A, SSCTR recheck fix (#151; SSCTR_I151_RECHECK_CCP_PLAN2A.md: RUNQ c5 and c6, STRDOSE c1, D1, P1, S1).
// The verifier of REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7, the successor of REPMILE-COACHINGCORE-V1-CCPPLAN2-AMENDMENT-6, in the same
// controlled track, versioned BESIDE the seven earlier records (it rewrites none). A copy of scripts/v1-ccpplan2-amendment.mjs with the chain, the
// base and the declarations of this amendment. It binds, and --check proves, what that script proves, over the base fcd8316 (the head of PR #166
// the SSCTR rechecked).
// Narrative fields come from audits/v1-ios-integration-2026-11-26/results/plan2-exit/AMENDMENT_7_INPUTS.json.
//   node CoachingCore/scripts/v1-ccpplan2-recheck-amendment.mjs --write --commit <HEAD sha> | --check
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath,pathToFileURL} from 'node:url';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..','..');
const REVISION='REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7',RECORD='CoachingCore/v1/CCPPLAN2_RECHECK_V1.json';
const CHAIN=[
 {record:'CoachingCore/v1/FINAL_RELEASE_FREEZE_V1.json',recordCommit:'6482749',revision:'REPMILE-COACHINGCORE-V1-FINAL-RELEASE-FREEZE'},
 {record:'CoachingCore/v1/FIVE_ZONE_AMENDMENT_V1.json',recordCommit:'bec39c5',revision:'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-1'},
 {record:'CoachingCore/v1/HR5_RUNNA_AMENDMENT_V1.json',recordCommit:'9a88521',revision:'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-2'},
 {record:'CoachingCore/v1/CCP79_SAFETY_AMENDMENT_V1.json',recordCommit:'e7c35b6',revision:'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-3'},
 {record:'CoachingCore/v1/CCP79_ITEM6_AMENDMENT_V1.json',recordCommit:'3abf413',revision:'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4'},
 {record:'CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json',recordCommit:'36ee961',revision:'REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5'},
 {record:'CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json',recordCommit:'74c27c4',revision:'REPMILE-COACHINGCORE-V1-CCPPLAN2-AMENDMENT-6'}];
const PRIOR=CHAIN[6];
const BASE='fcd8316',MISSION='audits/v1-ios-integration-2026-11-26/results/plan2-exit',INPUTS=MISSION+'/AMENDMENT_7_INPUTS.json';
const HOST='ios/Packages/CoachingHost',RES=HOST+'/Sources/CoachingHost/Resources';
const AMENDED={
 'CoachingCore/src/r6-program.mjs':{items:['RUNQ-c6','RUNQ-c5','STRDOSE-c1','P1'],change:'under op.planQuality only: qualityFor holds the largest ladder step that fits the declared minutes (progression.heldForTime); a GENERAL/REGULAR structured run carries alternative {role:EASY, minutes} and its explanation (the session keeps any alternative); a loadless accessory row holds at the top of its range with the dose-holds note; the plan records ruleView. Without it every expression is the R6 one.'},
 'CoachingCore/src/r6-authority.mjs':{items:['P1'],change:'viewOptions: a caller that states no planQuality reviews a plan under the view its ruleView names; an explicit flag decides.'},
 'CoachingCore/src/r6-adaptation.mjs':{items:['P1','D1'],change:'evaluateProgram and historicalStateOf read the authority through viewOptions; finishProposal, under the view, sets ruleView and adds the PLAN_RULES_UPDATED note once, on the review that first re-plans a plan made without the view, and drops it at the next.'},
};
const AMENDED_TESTS={
 'CoachingCore/test/v1san-runtime-integrity.test.mjs':'pointed at REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7, keeping its class-based checks (HISTORICAL_TEST_POLICY section 4 rule 1)',
 'CoachingCore/test/HISTORICAL_TESTS.json':'only the titles of the repointed runtime-integrity tests its entries name as successors (no entry added)',
 'CoachingCore/scripts/suite-manifest.mjs':'LAYER_RECORD names the new historical-layer record version (REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-7)',
 'CoachingCore/test/v1plan2-quality-matrix.test.mjs':'six tests added, one per recheck condition (RUNQ c6, RUNQ c5, STRDOSE c1, D1, P1, S1); the twelve phase A tests unchanged',
};
const ADDED=['CoachingCore/scripts/v1-ccpplan2-recheck-amendment.mjs'];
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
 return {out,bad,list,bundle:b.info,diffs,prior};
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
 const rec={revision:REVISION,kind:'VERSIONED_AMENDMENT_BESIDE_THE_ORIGINAL_FREEZE_AND_THE_SIX_AMENDMENTS',supersedesForTheRuntime:PRIOR.revision,
  chain:CHAIN.map(R=>({revision:R.revision,record:R.record,recordCommit:R.recordCommit,recordSha256:sha(R.record)})),
  prior:{revision:PRIOR.revision,filesDigest:c.prior.filesDigest,fileCount:c.prior.fileCount,bundleSha256:c.prior.bundle?.sha256??null},
  commit:head,base:BASE,amended:Object.entries(AMENDED).map(([file,a])=>({file,bound:c.prior.files[file],now:files[file],...a,diffSha256:shaText(c.diffs[file]),diffLines:c.diffs[file].split('\n').length})),
  amendedTests:AMENDED_TESTS,added:ADDED,preserved:c.out,bundle:c.bundle,...inputs,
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
