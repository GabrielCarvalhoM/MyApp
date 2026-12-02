// REPMILE CoachingCore V1, engine PR stack brought up to claude/v1-ios-integration (front A, 2026-12-02): the verifier of
// REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-3 (PR #166, reconciling I161-REDFLAG-AMENDMENT-8), a copy of v1-integration-reconciliation-2.mjs
// (kept unchanged) with the chain, the base, the branch below and the carried files of this branch. A reconciliation record versioned BESIDE the
// amendment chain. It rewrites no record and
// amends no runtime byte. Why it exists: since AMENDMENT-3 every record binds the CoachingHost production bundle by sha256, and the bundle also
// links non-CoachingCore modules (the shared app-projections.mjs). Merging the integration brought CCP-ONB-1's app-projections.mjs (#109), so the
// relinked bundle has new bytes while every CoachingCore byte is the one the amendment in force binds. The record binds the same runtime as the
// amendment in force and the relinked bundle; --check proves:
// - the records of the chain are byte-identical to their own commits;
// - every file the amendment in force binds is byte-identical and the runtime reads exactly those files (no amended file);
// - nothing in CoachingCore changed since BASE (the branch head before the merge) but the files this record declares; nothing untracked;
// - MERGE is the merge of BASE and BELOW (the branch below, already merged with INTEGRATION);
// - the production bundle: its sha256 is its manifest's, every CoachingCore module the bound source, every asset the bound data file, export gate
//   0, pinned in BundlePin.swift;
// - against the bundle the amendment in force recorded (its build manifest at the record's commit): the same CoachingCore modules at the same
//   sha256, the same assets manifest, and the only modules that differ are the RELINKED ones, each at the bytes of INTEGRATION.
// Design and procedure: audits/v1-ios-integration-2026-11-26/results/engine-stack-sync/RECONCILIATION.md.
//   node CoachingCore/scripts/v1-integration-reconciliation-3.mjs --write --commit <HEAD sha> | --check
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath,pathToFileURL} from 'node:url';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..','..');
const REVISION='REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-3',RECORD='CoachingCore/v1/INTEGRATION_RECONCILIATION_3_V1.json';
const CHAIN=[
 {record:'CoachingCore/v1/FINAL_RELEASE_FREEZE_V1.json',recordCommit:'6482749',revision:'REPMILE-COACHINGCORE-V1-FINAL-RELEASE-FREEZE'},
 {record:'CoachingCore/v1/FIVE_ZONE_AMENDMENT_V1.json',recordCommit:'bec39c5',revision:'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-1'},
 {record:'CoachingCore/v1/HR5_RUNNA_AMENDMENT_V1.json',recordCommit:'9a88521',revision:'REPMILE-COACHINGCORE-V1-FIVE-ZONE-AMENDMENT-2'},
 {record:'CoachingCore/v1/CCP79_SAFETY_AMENDMENT_V1.json',recordCommit:'e7c35b6',revision:'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-3'},
 {record:'CoachingCore/v1/CCP79_ITEM6_AMENDMENT_V1.json',recordCommit:'3abf413',revision:'REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4'},
 {record:'CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json',recordCommit:'36ee961',revision:'REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5'},
 {record:'CoachingCore/v1/INTEGRATION_RECONCILIATION_1_V1.json',recordCommit:'d4c619c',revision:'REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-1'},
 {record:'CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json',recordCommit:'74c27c4',revision:'REPMILE-COACHINGCORE-V1-CCPPLAN2-AMENDMENT-6'},
 {record:'CoachingCore/v1/CCPPLAN2_RECHECK_V1.json',recordCommit:'0fc9a04',revision:'REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7'},
 {record:'CoachingCore/v1/I161_REDFLAG_BEFORE_WEEK1_V1.json',recordCommit:'1d19b7f',revision:'REPMILE-COACHINGCORE-V1-I161-REDFLAG-AMENDMENT-8'},
 {record:'CoachingCore/v1/INTEGRATION_RECONCILIATION_2_V1.json',recordCommit:'89c0d41',revision:'REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-2'}];
const IN_FORCE=CHAIN[9];
const BASE='9d0907c',INTEGRATION='5235013',MERGE='3a066eb',BRANCH='claude/v1-ios-integration-i151-ccp-plan2 (PR #166)';
const BELOW='7061cb9',BELOW_BRANCH='claude/v1-ios-integration-i125-d24-exit (PR #150, at claude/v1-ios-integration 5235013 through #117)';
// What the branch below brought into CoachingCore with the merge: the two earlier reconciliations (history here: AMENDMENT-4 and AMENDMENT-5).
const CARRIED=['CoachingCore/scripts/v1-integration-reconciliation-1.mjs','CoachingCore/v1/INTEGRATION_RECONCILIATION_1_V1.json','CoachingCore/scripts/v1-integration-reconciliation-2.mjs','CoachingCore/v1/INTEGRATION_RECONCILIATION_2_V1.json'];
const RELINKED={'ios/Packages/CoachingPresentation/Facade/app-projections.mjs':'CCP-ONB-1 (#109, integration commit 2e35f9c4): the shared app projections read the onboarding fields the engine already reads (RM-APP-PROJECTIONS-2); a presentation module, not CoachingCore.'};
const HOST='ios/Packages/CoachingHost',RES=HOST+'/Sources/CoachingHost/Resources';
const AMENDED_TESTS={
 'CoachingCore/test/v1san-runtime-integrity.test.mjs':'pointed at REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-3 (the runtime is still the bytes of '+IN_FORCE.revision+'), keeping its class-based checks (HISTORICAL_TEST_POLICY section 4 rule 1)',
 'CoachingCore/test/HISTORICAL_TESTS.json':'only the titles of the repointed runtime-integrity tests its entries name as successors (no entry added)',
 'CoachingCore/scripts/suite-manifest.mjs':'LAYER_RECORD names the new historical-layer record version (REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-8R)',
};
const ADDED=['CoachingCore/scripts/v1-integration-reconciliation-3.mjs'];
const sha=f=>createHash('sha256').update(fs.readFileSync(path.join(ROOT,f))).digest('hex');
const shaText=t=>createHash('sha256').update(t).digest('hex');
const git=(...a)=>execFileSync('git',a,{cwd:ROOT,encoding:'utf8',maxBuffer:1<<28});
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
 for(const a of am)if(!list.includes(a.key)||sha(a.key)!==a.sha256||sha(RES+'/assets/'+a.file)!==a.sha256)bad.push('production bundle asset differs from the bound data file: '+a.key);
 if(bm.exportGate?.mismatches!==0)bad.push('export gate mismatches');
 const pin=fs.readFileSync(path.join(ROOT,HOST,'Sources/CoachingHost/BundlePin.swift'),'utf8');
 if(!pin.includes(`"${js}"`))bad.push('BundlePin.swift does not pin the production bundle');
 return {bad,bm,info:{file:RES+'/coachinghost.js',sha256:js,bytes:bm.bundle.bytes,modules:bm.modules.length,coachingCoreModules:core.length,assets:am.length,
  assetsManifestSha256:sha(RES+'/assets-manifest.json'),buildManifestSha256:sha(RES+'/build-manifest.json'),entry:bm.entry,exportGate:bm.exportGate,pin:HOST+'/Sources/CoachingHost/BundlePin.swift'}};
}
/** The bundle the amendment in force recorded against the relinked one: only the RELINKED modules may differ, each at INTEGRATION's bytes. */
function relinkedOf(inForce,bm){
 const bad=[],was=JSON.parse(git('show',`${IN_FORCE.recordCommit}:${RES}/build-manifest.json`)),wasAssets=git('show',`${IN_FORCE.recordCommit}:${RES}/assets-manifest.json`);
 if(was.bundle.sha256!==inForce.bundle?.sha256)bad.push('the build manifest at '+IN_FORCE.recordCommit+' is not the bundle '+IN_FORCE.revision+' records');
 if(shaText(wasAssets)!==sha(RES+'/assets-manifest.json'))bad.push('the assets manifest differs from the one '+IN_FORCE.revision+' recorded');
 if(was.entry!==bm.entry)bad.push('the bundle entry differs from the one '+IN_FORCE.revision+' recorded');
 const before=new Map(was.modules.map(m=>[m.file,m.sha256])),after=new Map(bm.modules.map(m=>[m.file,m.sha256]));
 const differ=[...new Set([...before.keys(),...after.keys()])].filter(f=>before.get(f)!==after.get(f)).sort();
 const want=Object.keys(RELINKED).sort();
 if(differ.join()!==want.join())bad.push(`bundle modules that differ from the recorded bundle: ${differ.join(', ')||'none'}; declared: ${want.join(', ')}`);
 if(differ.some(f=>f.startsWith('CoachingCore/')))bad.push('a CoachingCore module differs from the recorded bundle');
 const relinked=want.map(f=>{const at=shaText(git('show',`${INTEGRATION}:${f}`));
  if(after.get(f)!==sha(f)||sha(f)!==at)bad.push(f+': not the bytes of the integration commit '+INTEGRATION);
  return {file:f,bundledBefore:before.get(f)??null,now:after.get(f)??null,integrationSha256:at,why:RELINKED[f]};});
 return {bad,relinked,priorBundle:{sha256:was.bundle.sha256,bytes:was.bundle.bytes,buildManifestAt:IN_FORCE.recordCommit}};
}
async function checks(){
 const out=[],bad=[];
 for(const R of CHAIN){const t=git('show',`${R.recordCommit}:${R.record}`);(shaText(t)===sha(R.record)?out:bad).push(`${R.revision}: its record is byte-identical to ${R.recordCommit} (not rewritten)`);}
 const inForce=JSON.parse(git('show',`${IN_FORCE.recordCommit}:${IN_FORCE.record}`));
 const same=Object.entries(inForce.files).filter(([f,h])=>fs.existsSync(path.join(ROOT,f))&&sha(f)===h).length,all=Object.keys(inForce.files).length;
 (same===all?out:bad).push(`${IN_FORCE.revision}: ${same}/${all} of its bound files byte-identical; no amended file`);
 const parents=git('rev-list','--parents','-n','1',MERGE).trim().split(' ').slice(1),full=x=>git('rev-parse',x).trim();
 let below=false;try{git('merge-base','--is-ancestor',INTEGRATION,BELOW);below=true;}catch{}
 (parents.length===2&&parents[0]===full(BASE)&&parents[1]===full(BELOW)&&below?out:bad).push(`${MERGE} is the merge of ${BASE} (${BRANCH}) and ${BELOW} (${BELOW_BRANCH}), which contains ${INTEGRATION} (claude/v1-ios-integration)`);
 const changed=git('diff','--name-only',BASE,'--','CoachingCore').split('\n').filter(Boolean),declared=[...Object.keys(AMENDED_TESTS),...ADDED,...CARRIED,RECORD];
 const undeclared=changed.filter(f=>!declared.includes(f));
 (undeclared.length?bad:out).push(undeclared.length?'CHANGED and not declared: '+undeclared.join(', '):`nothing else changed in CoachingCore since ${BASE} (${changed.length} files)`);
 const untracked=git('ls-files','--others','--exclude-standard','--','CoachingCore').split('\n').filter(Boolean);
 (untracked.length?bad:out).push(untracked.length?'UNTRACKED: '+untracked.join(', '):'no untracked file in CoachingCore');
 const list=consumed(),missing=list.filter(f=>!fs.existsSync(path.join(ROOT,f)));(missing.length?bad:out).push(missing.length?'MISSING: '+missing.join(', '):`every file the runtime reads is present (${list.length})`);
 const extra=list.filter(f=>!Object.hasOwn(inForce.files,f)),gone=Object.keys(inForce.files).filter(f=>!list.includes(f));
 (extra.length||gone.length?bad:out).push(extra.length||gone.length?`CONSUMED and not declared: +${extra.join(', +')} -${gone.join(', -')}`:`the runtime reads exactly the ${list.length} files ${IN_FORCE.revision} binds`);
 const Z=await import(pathToFileURL(path.join(ROOT,'CoachingCore/src/v1-heart-rate-zones.mjs')).href);
 (Z.HR5_FILE_SHA256===Z.HR5_SHA256?out:bad).push(`five-zone values revision 2 are the pinned bytes (${String(Z.HR5_SHA256).slice(0,12)})`);
 const auth=Z.fiveZoneAuthority();(auth.approved===JSON.parse(git('show',`${CHAIN[2].recordCommit}:${CHAIN[2].record}`)).enabling?.approved?out:bad).push(`V1X-RUN-HR-FIVE-ZONE enabling state unchanged (${auth.approved?'ENABLED':'NOT ENABLED'})`);
 const b=bundleOf(list);if(b.bad.length)bad.push(...b.bad);else out.push(`production bundle ${b.info.sha256.slice(0,16)}: ${b.info.coachingCoreModules} CoachingCore modules equal to the bound sources, ${b.info.assets} assets equal to the bound data files, pinned in BundlePin.swift`);
 const r=relinkedOf(inForce,b.bm);if(r.bad.length)bad.push(...r.bad);else out.push(`against the bundle ${IN_FORCE.revision} recorded (${r.priorBundle.sha256.slice(0,16)}): only ${r.relinked.map(x=>x.file).join(', ')} differ, at the bytes of ${INTEGRATION}`);
 return {out,bad,list,bundle:b.info,inForce,relinked:r};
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
 const files=Object.fromEntries(c.list.map(f=>[f,sha(f)]));
 const rec={revision:REVISION,kind:'INTEGRATION_RECONCILIATION_BESIDE_THE_AMENDMENT_CHAIN (no runtime byte amended; the production bundle relinked)',
  reconciles:IN_FORCE.revision,runtime:`the bytes ${IN_FORCE.revision} binds, unchanged`,
  why:'Since AMENDMENT-3 the records bind the CoachingHost production bundle by sha256. Merging claude/v1-ios-integration into the engine branch relinked the bundle with the integration\'s non-CoachingCore modules; CoachingCore is unchanged by the merge. The earlier records are never rewritten: this record binds the same runtime and the relinked bundle, and proves the bundle differs only in the declared non-CoachingCore modules, at the integration\'s bytes.',
  chain:CHAIN.map(R=>({revision:R.revision,record:R.record,recordCommit:R.recordCommit,recordSha256:sha(R.record)})),
  inForce:{revision:IN_FORCE.revision,record:IN_FORCE.record,recordCommit:IN_FORCE.recordCommit,filesDigest:c.inForce.filesDigest,fileCount:c.inForce.fileCount,bundleSha256:c.inForce.bundle?.sha256??null},
  commit:head,base:BASE,branch:BRANCH,integration:{commit:git('rev-parse',INTEGRATION).trim(),merge:git('rev-parse',MERGE).trim(),below:git('rev-parse',BELOW).trim(),belowBranch:BELOW_BRANCH},carried:CARRIED,
  priorBundle:c.relinked.priorBundle,relinked:c.relinked.relinked,
  amended:[],amendedTests:AMENDED_TESTS,added:ADDED,preserved:c.out,bundle:c.bundle,
  files,fileCount:c.list.length,filesDigest:createHash('sha256').update(JSON.stringify(files)).digest('hex')};
 if(rec.filesDigest!==c.inForce.filesDigest){console.error('the runtime files digest is not the one '+IN_FORCE.revision+' records');process.exit(1);}
 fs.writeFileSync(path.join(ROOT,RECORD),JSON.stringify(rec,null,1)+'\n');console.log(`${REVISION}: written, ${c.list.length} files bound, production bundle ${c.bundle.sha256.slice(0,16)}`);
}else{
 if(!fs.existsSync(path.join(ROOT,RECORD))){console.error('no record');process.exit(1);}
 const rec=JSON.parse(fs.readFileSync(path.join(ROOT,RECORD),'utf8'));
 if(rec.revision!==REVISION||rec.reconciles!==IN_FORCE.revision||rec.fileCount!==Object.keys(rec.files).length||rec.filesDigest!==createHash('sha256').update(JSON.stringify(rec.files)).digest('hex')||rec.filesDigest!==c.inForce.filesDigest){console.error('the record\'s revision, the amendment it reconciles, fileCount or filesDigest does not match');process.exit(1);}
 const diff=Object.entries(rec.files).filter(([f,h])=>!fs.existsSync(path.join(ROOT,f))||sha(f)!==h).map(([f])=>f),extra=c.list.filter(f=>!Object.hasOwn(rec.files,f));
 if(diff.length||extra.length){console.error((diff.length?'NOT byte-identical: '+diff.join(', '):'')+(extra.length?' NOT BOUND: '+extra.join(', '):''));process.exit(1);}
 if(rec.bundle?.sha256!==c.bundle.sha256){console.error('the production bundle is not the one the record binds');process.exit(1);}
 if(JSON.stringify(rec.relinked)!==JSON.stringify(c.relinked.relinked)){console.error('the relinked modules are not the recorded ones');process.exit(1);}
 for(const l of c.out)console.log(l);console.log(`${REVISION}: ${rec.fileCount}/${rec.fileCount} consumed files byte-identical (the runtime of ${IN_FORCE.revision}); production bundle ${rec.bundle.sha256.slice(0,16)} as recorded; ${rec.relinked.length} relinked module, no amended file`);
}
