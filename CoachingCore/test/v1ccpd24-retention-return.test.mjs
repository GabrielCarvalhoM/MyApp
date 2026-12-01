// REPMILE CoachingCore CCP-D24 (#125, Founder decision 7290226609; SSCTR_MINIMAL_RETURN.md section 3): the return from an onboarding retention.
// An athlete whose enrolment was held (no plan, nothing recorded) enrols again with `retentionReturn` = {readiness:{warningSigns, declaredRecovered,
// sports}} and the six Cuidados items answered again in the intake. Through the real integration boundary, synthetic athletes, in-memory store.
// Each behaviour test below failed first on the runtime before CCP-D24 (the block was ignored: a plain first plan, no floor, no declaration).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {athlete,athleteA,S,createIntegration,createBoundary} from './v1int-helpers.mjs';
import {READINESS_SIGNS,URGENT_SIGNS,isF08Fact,readableF08,standingHolds} from '../src/v1-f08.mjs';
import {RETENTION_ORIGIN} from '../src/boundary/custody.mjs';

const BASE=JSON.parse(fs.readFileSync(new URL('./v1ccpd24-enroll-base-digests.json',import.meta.url),'utf8')).digests;
const CONSENTS={COACHING:true,HEALTH_SIGNALS:true,LEARNING:true};
const NO=Object.fromEntries(READINESS_SIGNS.map(k=>[k,false]));
const CLIN='CLINICAL_HUMAN_REQUIRED',URG='URGENT_CARE_ADVISED',PRO='PROFESSIONAL_ASSESSMENT';
const rr=()=>({readiness:{warningSigns:{...NO},declaredRecovered:true,sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}}});
let n=0;
/** A retained athlete (the onboarding answered with pain: CLINICAL, nothing stored), then the return enrolment. */
function retained({merges=false,edit=i=>i,first=i=>{i.athlete.eligibility.pain=true;}}={}){
 const id=`d24-${++n}`,t=athlete({id,weeks:8}),i=athleteA({weeks:8,id});edit(i);
 // The merged answers (M1, M2, M4) are read only by an integration built with retentionMerges (off by default, pending Core and SEC).
 if(merges){t.it=createIntegration({store:t.store,key:'v1int-synthetic-key',clock:()=>t.clock,engine:S,retentionMerges:true});t.api=createBoundary({custody:t.it,now:()=>t.clock});}
 const held=JSON.parse(JSON.stringify(i));first(held);const h=t.it.enroll({actor:t.actor,intake:held,consents:CONSENTS});
 assert.equal(h.enrolled,false);assert.equal(t.store.raw(id),null,'the retention stores nothing');
 t.back=(ret,{intake=i,consents=CONSENTS}={})=>t.it.enroll({actor:t.actor,intake,consents,retentionReturn:ret});
 t.intake=i;return t;
}
const nothingStored=t=>assert.equal(t.store.raw(t.id),null,'nothing is stored');

test('CCP-D24: without retentionReturn, enrolment answers and stores exactly as before (5 pinned cases)',()=>{
 const sha=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex');
 const CASES={plain:i=>i,clinical:i=>{i.athlete.eligibility.pain=true;},unconfirmed:i=>{delete i.athlete.eligibility.status;},pregnancy:i=>{i.athlete.specialPopulation=['PREGNANCY'];},noHealthConsent:i=>i};
 for(const [name,edit] of Object.entries(CASES)){const id='d24-base-'+name,t=athlete({id,weeks:8}),i=athleteA({weeks:8,id});edit(i);
  const a=t.it.enroll({actor:t.actor,intake:i,consents:{...CONSENTS,HEALTH_SIGNALS:name!=='noHealthConsent'}});
  assert.equal(sha({answer:a,stored:t.store.raw(id)??null}),BASE[name],name);}
});
test('CCP-D24 step 1: an urgent sign answered yes routes to urgent care at once, whatever else is missing or refused; nothing is stored',()=>{
 for(const k of URGENT_SIGNS.filter(x=>READINESS_SIGNS.includes(x))){const t=retained(),a=t.back({readiness:{warningSigns:{[k]:true}}});
  assert.equal(a.status,CLIN,k);assert.equal(a.guidance.level,URG,k);assert.deepEqual(a.warningSigns,[k]);assert.equal(a.enrolled,false);nothingStored(t);}
 {const t=retained(),x=rr();x.readiness.warningSigns.faintingOrDizziness=true;x.readiness.returnSpeed='FASTER';x.readiness.hold={eventId:'x'};const a=t.back(x);
  assert.equal(a.guidance.level,URG,'refused fields never delay the urgent route');nothingStored(t);}
 {const t=retained(),x=rr();x.readiness.exerciseResponse={breathlessChestDizzyOrRacingWithExercise:true};const a=t.back(x);assert.equal(a.guidance.level,URG,'an urgent exercise item sent anyway');nothingStored(t);}
});
test('CCP-D24 step 2: any other yes keeps the retention at the highest level of the items answered yes, never lowered (#124)',()=>{
 {const t=retained(),x=rr();x.readiness.warningSigns.swelling=true;const a=t.back(x);assert.equal(a.status,CLIN);assert.equal(a.guidance.level,PRO);assert.deepEqual(a.warningSigns,['swelling']);nothingStored(t);}
 {const t=retained(),x=rr(),i=JSON.parse(JSON.stringify(t.intake));i.athlete.eligibility.injury=true;const a=t.back(x,{intake:i});assert.equal(a.status,CLIN);assert.equal(a.guidance.level,PRO);nothingStored(t);}
 {const t=retained(),x=rr(),i=JSON.parse(JSON.stringify(t.intake));i.athlete.eligibility.illness=true;x.readiness.warningSigns.chestPainPressureOrTightness=true;const a=t.back(x,{intake:i});assert.equal(a.guidance.level,URG,'a flag never lowers an urgent sign');nothingStored(t);}
 {const t=retained(),x=rr(),i=JSON.parse(JSON.stringify(t.intake));i.athlete.pause={weeks:3,reasonCategory:'ILLNESS'};const a=t.back(x,{intake:i});assert.equal(a.status,CLIN,'an honest clinical pause cause holds');nothingStored(t);}
});
test('CCP-D24 step 3-4: a missing or refused item is asked, listing only what is missing; nothing is stored',()=>{
 {const t=retained(),x=rr();delete x.readiness.warningSigns.feverOrChills;const a=t.back(x);assert.equal(a.status,'ASK');assert.deepEqual(a.missingInputs,['retentionReturn.readiness.warningSigns.feverOrChills']);nothingStored(t);}
 {const t=retained(),x=rr();delete x.readiness.sports.STRENGTH;const a=t.back(x);assert.deepEqual(a.missingInputs,['retentionReturn.readiness.sports.STRENGTH.ready']);nothingStored(t);}
 {const t=retained(),i=JSON.parse(JSON.stringify(t.intake));delete i.athlete.eligibility.clinicalConcern;const a=t.back(rr(),{intake:i});assert.equal(a.status,'ASK');assert.ok(a.missingInputs.includes('athlete.eligibility.clinicalConcern'));nothingStored(t);}
 for(const [k,v] of [['returnSpeed','BALANCED'],['hold',{eventId:'e'}],['exerciseResponse',{muchHigherEffortThanUsual:false}],['note','free text']]){const t=retained(),x=rr();x.readiness[k]=v;const a=t.back(x);
  assert.equal(a.status,'ASK',k);assert.deepEqual(a.missingInputs,[k==='note'?'retentionReturn.readiness.unrecognized':'retentionReturn.readiness.'+k]);nothingStored(t);}
 {const t=retained(),a=t.back({...rr(),mergedAnswers:{painNow:false}});assert.deepEqual(a.missingInputs,['retentionReturn.mergedAnswers'],'merged answers are off by default');nothingStored(t);}
 {const t=retained(),a=t.back(null);assert.equal(a.status,'ASK');nothingStored(t);}
});
test('CCP-D24 step 5: not recovered, or no sport ready, keeps the retention with its own status, the same each time (no ASK loop)',()=>{
 for(const edit of [x=>{x.readiness.declaredRecovered=false;},x=>{x.readiness.sports={RUN:{ready:false},STRENGTH:{ready:false}};}]){const t=retained(),x=rr();edit(x);
  const a=t.back(x),b=t.back(x);assert.equal(a.status,'NOT_READY_TO_RETURN');assert.deepEqual(a.missingInputs,[]);assert.equal(b.status,'NOT_READY_TO_RETURN');nothingStored(t);}
});
test('CCP-D24 step 6: the release makes a MODERATE-floored first plan and stores it with the sealed declaration, in one commit',()=>{
 const plain=athlete({id:'d24-plain',weeks:8});plain.it.enroll({actor:plain.actor,intake:athleteA({weeks:8,id:'d24-plain'}),consents:CONSENTS});
 const t=retained(),a=t.back(rr());
 assert.equal(a.status,'PROPOSED');assert.equal(a.enrolled,true);assert.equal(a.release.basis,'READINESS_DECLARATION');
 const doc=t.doc(),rows=t.rows(),row=rows.find(r=>r.fact==='READINESS_DECLARED');
 assert.equal(rows.length,1);assert.equal(row.eventId,a.release.readinessEventId);assert.equal(row.origin,RETENTION_ORIGIN);assert.equal(row.athleteId,t.id);
 assert.equal(row.readiness.declaredRecovered,true);assert.ok(READINESS_SIGNS.every(k=>row.readiness.warningSigns[k]===false));assert.equal(row.readiness.hold,null);
 assert.ok(!('reason' in row)&&!('cause' in row)&&!('pause' in row),'no cause is recorded');assert.equal(typeof row.inputHash,'string');
 assert.equal(readableF08([row],{athleteId:t.id,at:Infinity}).length,1,'the row is sealed and readable');assert.equal(standingHolds([row]).holds.length,0);
 const rs=doc.program.canonical.restart;assert.equal(rs.readinessEventId,a.release.readinessEventId);assert.equal(rs.fromRetention,true);assert.equal(rs.fromRecord,undefined,'no record is claimed');assert.equal(rs.minimumClass,'MODERATE');
 assert.equal(plain.doc().program.capability.run.class,'EASY_CURRENT','the same athlete without the return');assert.equal(doc.program.capability.run.class,'RESTART','floored');
 assert.equal(doc.program.capability.strength.returnFloor,true);assert.deepEqual(doc.program.capability.strength.known,[],'declared loads are not doses under the floor');
 const v=t.api.plan({actor:t.actor}).view;assert.equal(v.state,'RETURNING','a floored first plan is a return, as after a restart');assert.equal(v.hold,null);
 // A later review reads the declaration as the plan's own (no "plan older than the record" hold).
 const run=t.sessions(0).find(s=>s.sport==='RUN');t.set(run.date,'20:00');const r=t.weekly(run.date,[t.form(run)]);assert.notEqual(r.status,'HOLD');
 // Idempotent: the same return again changes nothing.
 const again=t.back(rr());assert.equal(again.error.code,'CONFLICT_ALREADY_ENROLLED');assert.equal(t.rows().filter(isF08Fact).length,1);
});
test('CCP-D24 step 6: one sport ready plans that sport only; the other stays out of the plan',()=>{
 const t=retained(),x=rr();x.readiness.sports.STRENGTH={ready:false};const a=t.back(x);assert.equal(a.status,'PROPOSED');
 const p=t.doc().program;assert.deepEqual(p.canonical.restart.notReady,['STRENGTH']);assert.equal(p.capability.strength.programmed,false);assert.equal(p.capability.run.class,'RESTART');
});
test('CCP-D24: an unconfirmed onboarding returns by the same full instrument; the health-signals consent is required; pregnancy stays out of V1',()=>{
 {const t=retained({first:i=>{delete i.athlete.eligibility.status;}}),a=t.back(rr());assert.equal(a.status,'PROPOSED');assert.equal(t.doc().program.canonical.restart.fromRetention,true);}
 {const t=retained(),a=t.back(rr(),{consents:{...CONSENTS,HEALTH_SIGNALS:false}});assert.equal(a.error.code,'CONSENT_REQUIRED');nothingStored(t);}
 {const t=retained(),i=JSON.parse(JSON.stringify(t.intake));i.athlete.specialPopulation=['PREGNANCY'];const a=t.back(rr(),{intake:i});assert.equal(a.status,'UNSUPPORTED');nothingStored(t);}
});
test('CCP-D24 merges M1, M2, M4 (behind retentionMerges, off by default): a "no" answers every key it names; a "yes" only the broad one',()=>{
 const m=x=>{const y=rr();delete y.readiness.warningSigns.painThatChangesMovement;delete y.readiness.warningSigns.injuryFromFallOrImpact;return {...y,...x};};
 const noCare=t=>{const i=JSON.parse(JSON.stringify(t.intake));for(const k of ['pain','persistentPain','injury'])delete i.athlete.eligibility[k];return i;};
 {const t=retained({merges:true}),a=t.back(m({mergedAnswers:{painNow:false,injuryNow:false}}),{intake:noCare(t)});assert.equal(a.status,'PROPOSED');
  const row=t.rows().find(r=>r.fact==='READINESS_DECLARED');assert.equal(row.readiness.merged.version,'D24-MERGE-1');assert.equal(row.readiness.warningSigns.painThatChangesMovement,false);}
 {const t=retained({merges:true}),a=t.back(m({mergedAnswers:{painNow:true,injuryNow:false}}),{intake:noCare(t)});assert.equal(a.status,CLIN);nothingStored(t);}
 {const t=retained({merges:true}),i=noCare(t);i.athlete.eligibility.injury=true;const a=t.back(m({mergedAnswers:{painNow:false,injuryNow:false}}),{intake:i});assert.equal(a.status,CLIN,'a yes sent on its own key still holds');nothingStored(t);}
 {const t=retained({merges:true}),x=m({mergedAnswers:{painNow:false,injuryNow:false,recoveredAndReady:true}});const a=t.back(x,{intake:noCare(t)});assert.deepEqual(a.missingInputs,['retentionReturn.mergedAnswers.recoveredAndReady'],'M4 only with a single sport');nothingStored(t);}
 {const t=retained({merges:true,edit:i=>{i.athlete.goals.strength='NONE';i.schedule.strengthDays=[];}});const x=m({mergedAnswers:{painNow:false,injuryNow:false,recoveredAndReady:true}});delete x.readiness.declaredRecovered;x.readiness.sports={};
  const a=t.back(x,{intake:noCare(t)});assert.equal(a.status,'PROPOSED',JSON.stringify(a.missingInputs));}
});
