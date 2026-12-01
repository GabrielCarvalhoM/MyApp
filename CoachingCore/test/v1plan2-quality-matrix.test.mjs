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
