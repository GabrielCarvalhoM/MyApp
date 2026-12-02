// CCP-79 item 6 (#123): the enroll answers of the regression cases of CoachingCore/test/v1ccp79-special-population.test.mjs (the same table and ids),
// on a given CoachingCore, as sha256 of the answer's JSON text; with --write, the digest file the test reads. Run it on the frozen runtime (6bc4362).
// Usage: node ccp79-item6-base-digests.mjs <repo root of the frozen runtime> [--write <digests.json>]
import fs from 'node:fs';
import {createHash} from 'node:crypto';
const ROOT=process.argv[2],out=process.argv[3]==='--write'?process.argv[4]:null;
const {athlete,athleteA}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const ABSENT=Symbol('absent');
const KNOWN={pregnancy:['PREGNANCY'],postpartum:['POSTPARTUM'],elite:['ELITE'],adolescent:['ADOLESCENT'],lower:['postpartum'],string:'PREGNANCY',both:['PREGNANCY','POSTPARTUM'],mixed:['PREGNANCY','PREGNANCY_OR_POSTPARTUM'],empty:[],absent:ABSENT,nullValue:null};
const BESIDE={ageOut:{sp:['PREGNANCY_OR_POSTPARTUM'],edit:i=>{i.athlete.ageYears=16;}},clinical:{sp:['PREGNANCY_OR_POSTPARTUM'],edit:i=>{i.athlete.eligibility={...i.athlete.eligibility,pain:true};}}};
const UNRECOGNIZED={combined:['PREGNANCY_OR_POSTPARTUM'],unspecified:['SPECIAL_POPULATION_UNSPECIFIED'],other:['MASTERS_ATHLETE'],word:'NONE',hyphen:['post-partum'],number:[1],nullItem:[null],object:{code:'PREGNANCY'}};
const enrol=(sp,edit,id)=>{const t=athlete({id,weeks:8}),i=athleteA({weeks:8,id});if(sp===ABSENT)delete i.athlete.specialPopulation;else i.athlete.specialPopulation=sp;if(edit)edit(i);
 return t.it.enroll({actor:t.actor,intake:i,consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:true}});};
const digests={};
for(const [name,sp,edit] of [...Object.entries(KNOWN).map(([k,sp])=>[k,sp,null]),...Object.entries(BESIDE).map(([k,c])=>[k,c.sp,c.edit])]){
 const a=enrol(sp,edit,'ccp79-sp-reg-'+name);digests[name]=createHash('sha256').update(JSON.stringify(a)).digest('hex');console.log(`${name.padEnd(12)} ${a.status} enrolled=${a.enrolled} ${a.reason??''}`);}
console.log('--- unrecognised codes (CCP-79 item 6 changes these):');
for(const [name,sp] of Object.entries(UNRECOGNIZED)){const a=enrol(sp,null,'ccp79-sp-unrec-'+name);console.log(`${name.padEnd(12)} ${JSON.stringify(sp).padEnd(36)} ${a.status} enrolled=${a.enrolled} ${a.reason??''}`);}
if(out){fs.writeFileSync(out,JSON.stringify({schema:'REPMILE-CCP79-ITEM6-BASE-1',note:'sha256 of the whole enroll answer (its JSON text) of each regression case of test/v1ccp79-special-population.test.mjs, computed on the frozen runtime 6bc4362 by audits/v1-ios-integration-2026-11-26/results/i79-engine-fixforward/replay/ccp79-item6-base-digests.mjs',cells:Object.keys(digests).length,digests},null,1)+'\n');console.log('written '+out);}
