// REPMILE CoachingCore CCP-79 item 6 (issue #123, Founder decision option B, comment 7230736057; REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4): a
// special-population code the engine does not recognise fails closed. Through the real integration boundary (enroll and restart), synthetic
// athletes, in-memory store.
// - Negative: a combined code (PREGNANCY_OR_POSTPARTUM), an unspecified one, any other string, 'NONE', a non-string item: UNSUPPORTED
//   (SPECIAL_POPULATION_UNRECOGNIZED), enrolled false, nothing stored; at a restart the plan in force is kept. Each failed first on the frozen
//   runtime (PROPOSED, enrolled).
// - Regression: the four known codes (any case), a list holding one of them with anything else, the empty list, the absent key, and an
//   unrecognised code beside an earlier scope (age) or a clinical flag: the whole enroll answer is byte-identical to the frozen runtime's
//   (v1ccp79-special-population-base-digests.json, computed on 6bc4362 with this file's own cases).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {athlete,athleteA} from './v1int-helpers.mjs';

const BASE=JSON.parse(fs.readFileSync(new URL('./v1ccp79-special-population-base-digests.json',import.meta.url),'utf8')).digests;
const CONSENTS={COACHING:true,HEALTH_SIGNALS:true,LEARNING:true};
const ABSENT=Symbol('absent');
/** Each case: the specialPopulation value sent, and an optional change of the intake (an earlier scope or a clinical flag). */
const UNRECOGNIZED={combined:['PREGNANCY_OR_POSTPARTUM'],unspecified:['SPECIAL_POPULATION_UNSPECIFIED'],other:['MASTERS_ATHLETE'],word:'NONE',hyphen:['post-partum'],number:[1],nullItem:[null],object:{code:'PREGNANCY'}};
const KNOWN={pregnancy:['PREGNANCY'],postpartum:['POSTPARTUM'],elite:['ELITE'],adolescent:['ADOLESCENT'],lower:['postpartum'],string:'PREGNANCY',both:['PREGNANCY','POSTPARTUM'],mixed:['PREGNANCY','PREGNANCY_OR_POSTPARTUM'],empty:[],absent:ABSENT,nullValue:null};
const BESIDE={ageOut:{sp:['PREGNANCY_OR_POSTPARTUM'],edit:i=>{i.athlete.ageYears=16;}},clinical:{sp:['PREGNANCY_OR_POSTPARTUM'],edit:i=>{i.athlete.eligibility={...i.athlete.eligibility,pain:true};}}};
let n=0;
/** The same cases are replayed on the frozen runtime by audits/.../i79-engine-fixforward/replay/ccp79-item6-base-digests.mjs, with the same ids. */
function enrolWith(sp,edit=null,id=`ccp79-sp-${++n}`){const t=athlete({id,weeks:8}),i=athleteA({weeks:8,id});
 if(sp===ABSENT)delete i.athlete.specialPopulation;else i.athlete.specialPopulation=sp;if(edit)edit(i);
 return {t,answer:t.it.enroll({actor:t.actor,intake:i,consents:CONSENTS})};}
const sha=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex');
const answerDigest=a=>sha(a);

test('CCP-79 item 6: an unrecognised or combined special-population code is UNSUPPORTED at enrolment, with no plan and nothing stored',()=>{
 for(const [name,sp] of Object.entries(UNRECOGNIZED)){const {t,answer:a}=enrolWith(sp);
  assert.equal(a.ok,true,name);assert.equal(a.status,'UNSUPPORTED',name);assert.equal(a.enrolled,false,name);
  assert.match(a.reason,/SPECIAL_POPULATION_UNRECOGNIZED$/,name);assert.equal(t.it.read({actor:t.actor}).ok,false,name+': nothing stored');
  assert.equal(t.api.plan({actor:t.actor}).error.code,'NOT_ENROLLED',name);}
});
test('CCP-79 item 6: a restart stating an unrecognised code is UNSUPPORTED and the plan in force is kept unchanged',()=>{
 for(const sp of [['PREGNANCY_OR_POSTPARTUM'],['SPECIAL_POPULATION_UNSPECIFIED']]){const {t,answer:e}=enrolWith([]);assert.equal(e.status,'PROPOSED');
  const before=t.doc();t.set('2026-11-20','10:00');const r=athleteA({weeks:8,id:t.id});r.asOf='2026-11-20';r.startDate='2026-11-23';r.athlete.eligibility.assessedAt='2026-11-20';r.athlete.specialPopulation=sp;
  const a=t.api.restart({actor:t.actor,intake:r,expectedVersion:t.version()});assert.equal(a.status,'UNSUPPORTED');assert.match(a.reason,/SPECIAL_POPULATION_UNRECOGNIZED/);
  const after=t.doc();assert.equal(after.program.hash,before.program.hash,'the plan in force is kept');assert.equal(t.api.plan({actor:t.actor}).view.state,'VALID_PLAN');}
});
test('CCP-79 item 6 regression: known codes, an empty list, an absent key and an unrecognised code beside an earlier scope or a clinical flag answer byte for byte as the frozen runtime',()=>{
 const cases=[...Object.entries(KNOWN).map(([k,sp])=>[k,sp,null]),...Object.entries(BESIDE).map(([k,c])=>[k,c.sp,c.edit])];
 assert.equal(cases.length,Object.keys(BASE).length);
 for(const [name,sp,edit] of cases){const {answer:a}=enrolWith(sp,edit,'ccp79-sp-reg-'+name);assert.equal(answerDigest(a),BASE[name],name+' differs from the frozen runtime');}
 // What those answers are (unchanged): the four known codes are outside V1; none stated is a plan; an earlier scope or a clinical flag keeps its route.
 assert.equal(enrolWith(['ELITE']).answer.reason,'Outside the V1 coaching population or event scope: SPECIAL_POPULATION_OUTSIDE_V1');
 assert.equal(enrolWith([]).answer.status,'PROPOSED');assert.equal(enrolWith(ABSENT).answer.status,'PROPOSED');
 assert.match(enrolWith(BESIDE.ageOut.sp,BESIDE.ageOut.edit).answer.reason,/POPULATION_OUTSIDE_V1_AGE_RANGE/);
 assert.equal(enrolWith(BESIDE.clinical.sp,BESIDE.clinical.edit).answer.status,'CLINICAL_HUMAN_REQUIRED');
});
