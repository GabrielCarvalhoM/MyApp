// REPMILE CoachingCore CCP-PLAN-2 phase A (#151; SSCTR #151 records SSCTR-I151-RUNQ, -RUNVOL, -STRDOSE; Founder addendum 01/12, plan-quality
// matrix): the plan-quality view (r6-authority.mjs PLAN_QUALITY), read only with `planQuality:true`. Synthetic profiles (v1plan2-profiles.mjs);
// the whole plan is read, not only week 1. Each behaviour test failed first on the runtime before phase A (the option was ignored: the R6 plan).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import * as S from '../src/v1-safety-index.mjs';
import {PLAN_QUALITY,r6Authority} from '../src/r6-authority.mjs';
import {programHash} from '../src/r6-program.mjs';
import {configurationOf} from '../src/r7b-repertoire.mjs';
import {createIntegration,memoryStore,ELIG} from './v1int-helpers.mjs';
import {PROFILES} from './v1plan2-profiles.mjs';

const PQ={planQuality:true};
const BASE=JSON.parse(fs.readFileSync(new URL('./v1plan2-r6-base-digests.json',import.meta.url),'utf8')).digests;
const digest=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex');
const plan=(name,o=PQ)=>{const r=S.generateProgram(structuredClone(PROFILES[name]),o);assert.ok(r?.program,`a plan for ${name}`);return r.program;};
const runs=(p,w)=>p.weeks[w].sessions.filter(s=>s.sport==='RUN'&&s.prescription);
const strength=(p,w)=>p.weeks[w].sessions.filter(s=>s.sport==='STRENGTH'&&s.prescription);
const rowsOf=(p,w)=>strength(p,w).flatMap(s=>s.prescription.exercises.map(e=>({...e,day:s.day,session:s})));
const quality=(p,w)=>runs(p,w).filter(s=>s.role==='QUALITY');
const loaded=e=>e.load?.mode!=='BODYWEIGHT'&&e.role!=='PRACTICE';
const kindOf=id=>configurationOf(id)?.kind;

test('PLAN-2A: off by default the engine is R6 byte for byte (18 matrix profiles = the 6030aee7 digests); the view changes no policy hash',()=>{
 for(const [name,i] of Object.entries(PROFILES))assert.equal(digest(S.generateProgram(structuredClone(i))),BASE[name],name);
 const r6=r6Authority(),pq=r6Authority(PQ);
 assert.equal(r6.policy.operational.planQuality,undefined);
 assert.equal(pq.policy.operational.planQuality,PLAN_QUALITY);
 assert.equal(pq.policyHash,r6.policyHash,'the R6 policy and its hash are unchanged');
 assert.ok(Object.isFrozen(PLAN_QUALITY)&&Object.isFrozen(PLAN_QUALITY.strength.goalDoses.GENERAL));
 assert.deepEqual(PLAN_QUALITY.records,['SSCTR-I151-RUNQ','SSCTR-I151-RUNVOL','SSCTR-I151-STRDOSE']);
});

test('PLAN-2A matrix invariants, every profile and every week: at most 4 sets, never to failure, one structured run a week at most and never next to the long run, the declared minutes kept, a valid hash',()=>{
 for(const name of Object.keys(PROFILES)){
  const p=plan(name),i=PROFILES[name],sc=i.schedule;
  assert.equal(p.hash,programHash(p),name);
  for(let w=0;w<p.weeks.length;w++){
   for(const e of rowsOf(p,w)){assert.ok(e.sets>=1&&e.sets<=4,`${name} w${w} ${e.id} sets ${e.sets}`);assert.ok(e.rir>=1,`${name} w${w} ${e.id} rir ${e.rir}`);}
   const q=quality(p,w);assert.ok(q.length<=1,`${name} w${w}: ${q.length} structured runs`);
   const long=runs(p,w).find(s=>s.role==='LONG');
   if(q.length&&long&&sc.runDays.length>=3)assert.ok(![1,6].includes(Math.abs(q[0].day-long.day)),`${name} w${w}: structured run next to the long run`);
   for(const s of runs(p,w)){
    if(s.role==='EASY')assert.ok(s.prescription.durationMinutes<=sc.runMinutes,`${name} w${w} easy ${s.prescription.durationMinutes} > ${sc.runMinutes}`);
    if(s.role==='LONG'){assert.ok(s.prescription.durationMinutes<=sc.longRunMinutes,`${name} w${w} long above the declared minutes`);
     if(['GENERAL','REGULAR'].includes(i.athlete.goals.run.kind))assert.ok(s.prescription.durationMinutes<=75,`${name} w${w} long above 75`);}
   }
  }
 }
});

test('PLAN-2A determinism: the same intake gives the same plan, byte for byte, for every profile',()=>{
 for(const name of Object.keys(PROFILES))assert.equal(digest(plan(name)),digest(plan(name)),name);
});

test('PLAN-2A RUNQ: GENERAL with an established runner has a weekly structured run after two easy weeks, strides from week 1, and the R6 plan had none',()=>{
 const p=plan('INTERMEDIATE_HYBRID'),r6=plan('INTERMEDIATE_HYBRID',{});
 assert.equal(p.capability.run.class,'EASY_CURRENT');
 assert.equal(quality(p,0).length+quality(p,1).length,0,'two easy weeks first');
 for(let w=2;w<p.weeks.length;w++)assert.equal(quality(p,w).length,1,`week ${w+1}`);
 assert.equal(quality(p,2)[0].prescription.family,'THRESHOLD');
 assert.ok(runs(p,0).some(s=>s.prescription.strides),'strides in week 1');
 assert.equal(r6.weeks.reduce((n,_,w)=>n+quality(r6,w).length,0),0,'R6: no structured run for GENERAL');
});

test('PLAN-2A RUNQ: REGULAR with a familiar threshold task starts the structured run at once; every other R6 gate stays (class, three run days)',()=>{
 const h=plan('CONSISTENT_HYBRID');assert.equal(h.capability.run.class,'QUALITY_FAMILIAR');
 assert.ok(quality(h,0).length+quality(h,1).length>=1);
 const two=plan('TWO_DAYS_EACH');
 assert.equal(two.weeks.reduce((n,_,w)=>n+quality(two,w).length,0),0);
 assert.ok(two.negotiation.some(x=>x.id==='QUALITY_NEEDS_THREE_RUN_DAYS'));
 for(const name of ['COMPLETE_BEGINNER','NEW_RUNNER_WHO_LIFTS','LIFTER_STARTING_TO_RUN']){const p=plan(name);assert.equal(p.capability.run.class,'WALK_JOG');assert.equal(p.weeks.reduce((n,_,w)=>n+quality(p,w).length,0),0,name);assert.ok(!runs(p,0).some(s=>s.prescription.strides),name);}
});

test('PLAN-2A RUNVOL: the GENERAL long run grows past its R6 target toward 75 min; below the target the declared minutes cap it and the plan says so',()=>{
 const p=plan('INTERMEDIATE_HYBRID'),r6=plan('INTERMEDIATE_HYBRID',{}),peak=x=>Math.max(...x.weeks.flatMap((_,w)=>runs(x,w).filter(s=>s.role==='LONG').map(s=>s.prescription.durationMinutes)));
 assert.ok(peak(p)>=70&&peak(p)<=75,`peak ${peak(p)}`);assert.ok(peak(p)>peak(r6),`R6 peak ${peak(r6)}`);
 const c=plan('LONG_RUN_CAPPED_BY_TIME'),n=c.negotiation.find(x=>x.id==='LONG_RUN_CAPPED_BY_DECLARED_MINUTES');
 assert.ok(n&&n.declaredMinutes===60&&n.goalTargetMinutes===75&&n.blocking===false);
 assert.ok(peak(c)<=60);
 assert.ok(!p.negotiation.some(x=>x.id==='LONG_RUN_CAPPED_BY_DECLARED_MINUTES'),'80 declared minutes cap nothing');
});

test('PLAN-2A STRDOSE: someone who already trains has no establishment week: week 1 is the full default dose by role at RIR >= 3, ramped in the session',()=>{
 const p=plan('INTERMEDIATE_HYBRID'),r6=plan('INTERMEDIATE_HYBRID',{});
 assert.equal(p.capability.strength.class,'FAMILIAR_UNKNOWN_LOAD');
 assert.ok(!p.phases.phases.includes('ESTABLISHMENT'));assert.equal(r6.phases.phases[0],'ESTABLISHMENT');
 const w1=rowsOf(p,0).filter(e=>loaded(e)&&e.day===0);
 for(const e of w1){
  const want=e.role==='MAIN'?[3,8]:kindOf(e.id)==='COMPOUND'?[3,10]:[3,12];
  assert.deepEqual([e.sets,e.reps],want,e.id);assert.ok(e.rir>=3,e.id);
  assert.ok(e.instructions.some(t=>/warm-up sets to a load that leaves 3 reps in reserve/.test(t))||/warm-up sets/.test(e.note??''),e.id);
 }
 assert.ok(rowsOf(r6,0).filter(loaded).every(e=>e.sets<=2),'R6: two establishment sets');
});

test('PLAN-2A STRDOSE: the STRENGTH goal main lifts are 4 x 4-6 from week 1; HYPERTROPHY may reach 4 sets after the first block',()=>{
 const s=plan('LIFTER_STARTING_TO_RUN');
 for(const e of rowsOf(s,0).filter(e=>e.role==='MAIN'&&loaded(e)))assert.ok(e.sets===4&&e.reps>=4&&e.reps<=6,`${e.id} ${e.sets}x${e.reps}`);
 const h=plan('HYPERTROPHY_PLUS_RUNNING');
 assert.ok(rowsOf(h,0).filter(e=>e.role==='MAIN'&&loaded(e)).every(e=>e.sets===3));
 assert.ok(h.weeks.some((_,w)=>rowsOf(h,w).some(e=>e.role==='MAIN'&&e.sets===4)));
});

test('PLAN-2A STRDOSE: a complete beginner keeps technique practice, then 2 x 12-15 at RIR >= 4, two sets through the first block, the default after it',()=>{
 const p=plan('COMPLETE_BEGINNER');
 assert.equal(p.capability.strength.class,'NONE');assert.equal(p.phases.phases[0],'ESTABLISHMENT');
 const first=rowsOf(p,0).filter(e=>loaded(e)&&e.exposure?.kind==='FIRST_ESTABLISH');
 assert.ok(first.length>0);
 for(const e of first)assert.ok(e.sets===2&&e.reps===12&&e.rir>=4,`${e.id} ${e.sets}x${e.reps}@${e.rir}`);
 const firstBlock=p.blocks.find(b=>['BUILD','DEVELOPMENT'].includes(b.family));
 for(let w=firstBlock.startWeek;w<firstBlock.endWeekExclusive;w++)assert.ok(rowsOf(p,w).every(e=>e.sets<=2),`week ${w+1}`);
 const after=firstBlock.endWeekExclusive;assert.ok(rowsOf(p,after).some(e=>e.role==='MAIN'&&e.sets>=3),'the default count after the first block');
});

test('PLAN-2A STRDOSE: a lower-body first exposure the day before the long run is one set fewer and says why; upper-body rows keep the full dose',()=>{
 const p=plan('FIRST_LOWER_BEFORE_LONG'),d4=rowsOf(p,0).filter(e=>e.day===4&&loaded(e));
 const lower=d4.filter(e=>e.region==='LOWER'),upper=d4.filter(e=>e.region==='UPPER');
 assert.ok(lower.length&&upper.length);
 for(const e of lower){assert.equal(e.exposure.contentReduction,'PLAN-Q-FIRST-EXPOSURE',e.id);assert.equal(e.sets,2,e.id);assert.ok(e.instructions.some(t=>/One set fewer/.test(t)));}
 for(const e of upper)assert.equal(e.sets,3,e.id);
});

test('PLAN-2A STRDOSE: when the declared time cannot hold the default dose, accessories go first, the main lifts stay, and the session says so',()=>{
 const p=plan('SHORT_SESSIONS');let trimmed=0;
 for(let w=0;w<p.weeks.length;w++)for(const s of strength(p,w)){
  assert.ok(s.prescription.durationMinutes<=30,`w${w} ${s.prescription.durationMinutes}`);
  if(!s.reasonCodes?.includes('STRENGTH_TRIMMED_TO_DECLARED_TIME'))continue;trimmed++;
  const t=p.templates.find(x=>x.type===s.templateType),mains=t.rows.filter(r=>r.role==='MAIN').length;
  if(!['TAPER','RACE_WEEK','POST_EVENT'].includes(p.weeks[w].phase))assert.equal(s.prescription.exercises.filter(e=>e.role==='MAIN').length,mains,`w${w} ${s.id}: a main lift was cut`);
 }
 assert.ok(trimmed>0);
 assert.ok(!plan('LONG_SESSIONS').weeks.some((_,w)=>strength(plan('LONG_SESSIONS'),w).some(s=>s.reasonCodes)),'75 min holds the default dose');
});

test('PLAN-2A through the integration boundary: planQuality:true makes the first plan and every review under the same view; off, the R6 plan',()=>{
 const seen=[],spy={...S,generateProgram:(i,o)=>{seen.push(['generate',o?.planQuality]);return S.generateProgram(i,o);},evaluateProgram:(p,r,o)=>{seen.push(['evaluate',o?.planQuality]);return S.evaluateProgram(p,r,o);}};
 const make=(planQuality,engine=S)=>{let clock=Date.parse('2026-11-25T12:00:00-03:00');const actor={athleteId:'p-intermediate'},it=createIntegration({store:memoryStore(),key:'v1plan2-synthetic-key',clock:()=>clock,engine,planQuality});
  const r=it.enroll({actor,intake:structuredClone(PROFILES.INTERMEDIATE_HYBRID),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:true}});
  assert.equal(r.enrolled,true,JSON.stringify(r.error??r.status));
  const read=()=>{const o=it.read({actor});assert.ok(o.ok);return o.doc;};
  return {it,actor,read,at:t=>{clock=Date.parse(t);}};};
 const on=make(true),off=make(false);
 assert.equal(digest(on.read().program.weeks),digest(plan('INTERMEDIATE_HYBRID').weeks));
 assert.equal(digest(off.read().program.weeks),digest(plan('INTERMEDIATE_HYBRID',{}).weeks));
 // A weekly review re-plans with the plan's own view: the boundary passes the option on every engine call.
 const t=make(true,spy);t.at('2026-12-06T20:00:00-03:00');
 const r=t.it.submit({actor:t.actor,clientRequestId:'w0',expectedVersion:t.read().version,review:{kind:'WEEKLY_REVIEW',eligibility:ELIG('2026-12-06'),observations:[]}});
 assert.equal(r.ok,true,JSON.stringify(r.error));
 assert.ok(seen.some(([k])=>k==='evaluate')&&seen.every(([,v])=>v===true),JSON.stringify(seen));
 const after=t.read().program;
 for(let w=1;w<after.weeks.length;w++)for(const e of rowsOf(after,w))assert.ok(e.sets<=4&&e.rir>=1);
 assert.ok(rowsOf(after,1).some(e=>e.role==='MAIN'&&e.sets===3),'the reviewed week keeps the plan-quality dose');
});

// ---- SSCTR recheck of CCP-PLAN-2A (SSCTR_I151_RECHECK_CCP_PLAN2A.md): the conditions, each with its test ----
const weeksWithQuality=p=>p.weeks.map((_,w)=>quality(p,w).length);
test('RECHECK RUNQ c6: in 30-min sessions the structured run holds the largest step that fits; once started it never comes and goes',()=>{
 for(const name of ['SHORT_SESSIONS','GENERAL_CONDITIONING']){
  const p=plan(name),q=weeksWithQuality(p),first=q.indexOf(1);assert.ok(first>=0,name);
  for(let w=first;w<q.length;w++)assert.equal(q[w],1,`${name} week ${w+1}: ${q.join('')}`);
  for(let w=first;w<q.length;w++){const s=quality(p,w)[0];assert.ok(s.prescription.durationMinutes<=PROFILES[name].schedule.runMinutes,`${name} w${w+1} fits the declared minutes`);}
  assert.ok(p.weeks.some((_,w)=>quality(p,w)[0]?.progression?.heldForTime),`${name}: a held step says so`);
 }
});
test('RECHECK RUNQ c5: a GENERAL or REGULAR structured run carries an equal easy alternative; a race plan and the R6 view do not add one',()=>{
 for(const name of ['INTERMEDIATE_HYBRID','CONSISTENT_HYBRID','SHORT_SESSIONS']){
  const p=plan(name),qs=p.weeks.flatMap((_,w)=>quality(p,w));assert.ok(qs.length,name);
  for(const s of qs){assert.equal(s.alternative?.role,'EASY',name);assert.ok(s.alternative.minutes<=PROFILES[name].schedule.runMinutes);assert.match(s.explanation,/equal alternative/);}
 }
 const race=plan('RACE_10K');assert.ok(race.weeks.flatMap((_,w)=>quality(race,w)).every(s=>!s.alternative));
});
test('RECHECK STRDOSE c1: a loadless accessory holds at the top of its range (never past 15 reps) and says the dose holds',()=>{
 for(const name of Object.keys(PROFILES)){const p=plan(name);for(let w=0;w<p.weeks.length;w++)for(const e of rowsOf(p,w))if(e.role!=='MAIN'&&e.role!=='PRACTICE')assert.ok(e.reps<=15,`${name} w${w+1} ${e.id} ${e.sets}x${e.reps}`);}
 const p=plan('BETTER_RUNNER_NO_RACE'),top=p.weeks.flatMap((_,w)=>rowsOf(p,w)).filter(e=>e.id==='dead-bug'&&e.reps===15);
 assert.ok(top.length>0);assert.ok(top.some(e=>/dose holds/.test(e.note??'')||e.instructions.some(t=>/dose holds/.test(t))));
});
const enrolment=(planQuality,id='p-intermediate',intake=PROFILES.INTERMEDIATE_HYBRID,store=memoryStore())=>{let clock=Date.parse('2026-11-25T12:00:00-03:00');const actor={athleteId:id},it=createIntegration({store,key:'v1plan2-synthetic-key',clock:()=>clock,engine:S,planQuality});
 const e=it.enroll({actor,intake:structuredClone(intake),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:true}});
 return {it,actor,store,e,read:()=>it.read({actor}).doc,at:t=>{clock=Date.parse(t);},weekly:(day,rid)=>{clock=Date.parse(day+'T20:00:00-03:00');return it.submit({actor,clientRequestId:rid,expectedVersion:it.read({actor}).doc.version,review:{kind:'WEEKLY_REVIEW',eligibility:ELIG(day),observations:[]}});}};};
test('RECHECK D1: a stored R6 plan re-planned under the view says once why its doses changed, and carries the view after',()=>{
 const r6=enrolment(false),store=r6.store;assert.equal(r6.read().program.ruleView,undefined);
 const app=createIntegration({store,key:'v1plan2-synthetic-key',clock:()=>Date.parse('2026-12-06T20:00:00-03:00'),engine:S,planQuality:true});
 const before=r6.read().program,w0=app.submit({actor:r6.actor,clientRequestId:'w0',expectedVersion:r6.read().version,review:{kind:'WEEKLY_REVIEW',eligibility:ELIG('2026-12-06'),observations:[]}});assert.equal(w0.ok,true);
 const after=app.read({actor:r6.actor}).doc.program,note=after.negotiation.filter(n=>n.id==='PLAN_RULES_UPDATED');
 assert.equal(after.ruleView,PLAN_QUALITY.version);assert.equal(note.length,1);assert.equal(note[0].blocking,false);
 assert.equal(digest(after.weeks[0]),digest(before.weeks[0]),'the week already under way is kept');
 const app2=createIntegration({store,key:'v1plan2-synthetic-key',clock:()=>Date.parse('2026-12-13T20:00:00-03:00'),engine:S,planQuality:true});
 assert.equal(app2.submit({actor:r6.actor,clientRequestId:'w1',expectedVersion:app.read({actor:r6.actor}).doc.version,review:{kind:'WEEKLY_REVIEW',eligibility:ELIG('2026-12-13'),observations:[]}}).ok,true);
 const later=app2.read({actor:r6.actor}).doc.program;assert.equal(later.ruleView,PLAN_QUALITY.version);assert.ok(!later.negotiation.some(n=>n.id==='PLAN_RULES_UPDATED'),'said once');
 const fresh=enrolment(true,'p-fresh').read().program;assert.equal(fresh.ruleView,PLAN_QUALITY.version);
 const t=enrolment(true,'p-fresh2');assert.equal(t.weekly('2026-12-06','f0').ok,true);assert.ok(!t.read().program.negotiation.some(n=>n.id==='PLAN_RULES_UPDATED'),'a plan made under the view has nothing to disclose');
});
test('RECHECK P1: a plan records the view it was made with; a caller with no flag reviews it under that view, an R6 plan stays R6',()=>{
 const p=plan('INTERMEDIATE_HYBRID'),r6=plan('INTERMEDIATE_HYBRID',{});assert.equal(p.ruleView,'CCP-PLAN-2A');assert.equal(r6.ruleView,undefined);
 const review={asOf:'2026-12-06T20:00:00-03:00',eligibility:ELIG('2026-12-06'),observations:[]};
 const noFlag=S.evaluateProgram(p,structuredClone(review)),flag=S.evaluateProgram(p,structuredClone(review),PQ);
 assert.equal(digest(noFlag),digest(flag),'no flag = the plan\'s own view');
 const r6NoFlag=S.evaluateProgram(r6,structuredClone(review)),r6Explicit=S.evaluateProgram(r6,structuredClone(review),{planQuality:false});
 assert.equal(digest(r6NoFlag),digest(r6Explicit),'an R6 plan without a flag stays R6');
});
test('RECHECK S1: with the view on, every safety outcome is the R6 one: clinical/pain, unknown eligibility, the onboarding return (D24), restart and walk/jog',()=>{
 const out=r=>JSON.stringify({ok:r.ok??null,status:r.status??null,enrolled:r.enrolled??null,level:r.guidance?.level??null,code:r.error?.code??null,asks:(r.missingInputs??r.ask??[]).length??null});
 const edits={pain:i=>{i.athlete.eligibility.pain=true;},persistentPain:i=>{i.athlete.eligibility.persistentPain=true;},clinicalConcern:i=>{i.athlete.eligibility.clinicalConcern=true;},unknown:i=>{i.athlete.eligibility={status:'UNKNOWN'};},unconfirmed:i=>{delete i.athlete.eligibility.status;}};
 for(const [k,f] of Object.entries(edits)){const i=structuredClone(PROFILES.INTERMEDIATE_HYBRID);f(i);
  const a=enrolment(true,'s1-'+k+'-on',i),b=enrolment(false,'s1-'+k+'-off',i);assert.equal(out(a.e),out(b.e),k);assert.notEqual(a.e.status,'PROPOSED',k);
  assert.equal(JSON.stringify(S.generateProgram(structuredClone(i),PQ).status),JSON.stringify(S.generateProgram(structuredClone(i)).status),k);}
 // The onboarding return (CCP-D24): a held athlete comes back; the decision and the MODERATE floor are the same under both views.
 const NO={};for(const s of ['feverOrChills','chestPainPressureOrTightness','breathlessAtRest','palpitationsAtRest','faintingOrDizziness','painThatChangesMovement','swelling','injuryFromFallOrImpact','gettingWorse','bodyWideAches','exhaustionAtRest','vomitingDiarrhoeaNauseaOrAbdominalPain','moderateOrSevereCough','severeHeadache','severeNoseOrThroat'])NO[s]=false;
 for(const [k,rr] of [['ready',{readiness:{warningSigns:NO,declaredRecovered:true,sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}}}],['notRecovered',{readiness:{warningSigns:NO,declaredRecovered:false,sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}}}],['sign',{readiness:{warningSigns:{...NO,chestPainPressureOrTightness:true},declaredRecovered:true,sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}}}]]){
  const res=[true,false].map(pq=>{const held=structuredClone(PROFILES.INTERMEDIATE_HYBRID);held.athlete.eligibility.pain=true;const x=enrolment(pq,`d24-${k}-${pq}`,held);
   const back=x.it.enroll({actor:x.actor,intake:structuredClone(PROFILES.INTERMEDIATE_HYBRID),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:true},retentionReturn:rr});
   return {o:out(back),cls:back.enrolled?JSON.stringify([x.read().program.capability.run.class,x.read().program.capability.strength.returnFloor??null]):null};});
  assert.deepEqual(res[0],res[1],k);
 }
 // Restart from the record: a nonclinical pause and a pause with pain answer alike.
 for(const [k,f] of [['schedule',i=>{i.athlete.pause={reasonCategory:'SCHEDULE',nonclinical:true,weeks:2};}],['pain',i=>{i.athlete.eligibility.pain=true;}]]){
  const res=[true,false].map(pq=>{const x=enrolment(pq,`rs-${k}-${pq}`);x.at('2026-12-10T10:00:00-03:00');const i={...structuredClone(PROFILES.INTERMEDIATE_HYBRID),asOf:'2026-12-10',startDate:'2026-12-14'};i.athlete.id=x.actor.athleteId;i.athlete.eligibility={...ELIG('2026-12-10')};f(i);
   const r=x.it.restart({actor:x.actor,intake:i,expectedVersion:x.read().version});return {o:out(r),cls:r.status==='PROPOSED'?x.read().program.capability.run.class:null};});
  assert.deepEqual(res[0],res[1],k);
 }
 // Walk/jog: the beginner's walk/jog sessions are the R6 ones.
 const on=plan('COMPLETE_BEGINNER'),off=plan('COMPLETE_BEGINNER',{});
 for(let w=0;w<on.weeks.length;w++)assert.equal(digest(runs(on,w).map(s=>s.prescription)),digest(runs(off,w).map(s=>s.prescription)),`walk/jog week ${w+1}`);
});
