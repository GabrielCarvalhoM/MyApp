// REPMILE #201 (SSCTR-I161-R2 C7 = QRE P1-1; blocks REAL_ATHLETE_READY): a clinical hold that stands after the plan's last day can be released, and
// only by the athlete's readiness declaration. The declaration after the end passes the readiness restart's own checks and is recorded
// (READINESS_DECLARED, bound to the holds on record) with nothing planned on the ended plan; the new plan (restartIntake) then applies the existing
// floor after a clinical hold (C-Q08-2: restart.minimumClass MODERATE, the sports not declared ready left out). A new plan or time alone never
// releases; a declaration before day 1 still releases nothing. Both the hold opened after the end (case B) and the hold opened in the last week
// that outlives the plan (case C). Also QRE P3-4: an integrity refusal outside the plan keeps its own reason. No new clinical rule: the routes and
// checks are the existing ones. Through the real integration boundary, synthetic athletes, both rule views.
// The behaviour tests failed first on REPMILE-COACHINGCORE-V1-I161-CLINICAL-ROUTES-AMENDMENT-9 (failing-first-amendment-10.txt).
import test from 'node:test';
import assert from 'node:assert/strict';
import {athlete,athleteA,ELIG,S,spy,readiness,addDays} from './v1int-helpers.mjs';

const CHEST={condition:'MILD_ILLNESS',warningSigns:{chestPainPressureOrTightness:true}};
const CHRONOLOGY='Review contract or chronology failed validation';
const view=t=>t.api.plan({actor:t.actor}).view;
const facts=(t,kind)=>t.rows().filter(o=>o?.fact===kind);
let n=0;
function enrolled({planQuality=false,engine}={}){
 const t=athlete({id:`i161d-${++n}-${planQuality}`,start:'2026-11-14T10:00:00-03:00',planQuality,...(engine?{engine}:{})});t.enroll();return t;
}
const lastDay=t=>addDays(t.doc().program.weeks.at(-1).startDate,6);
/** The updated intake of a new plan made on `day` (the app's restart), with its race moved after it. */
function newIntake(t,day){
 const u={...athleteA({weeks:8,id:t.id}),asOf:day,startDate:addDays(day,3)};u.athlete.eligibility=ELIG(day);delete u.athlete.pause;
 u.athlete.goals.run.event.date=addDays(u.startDate,8*7-1);return u;
}
const restart=(t,day)=>t.it.restart({actor:t.actor,intake:newIntake(t,day),expectedVersion:t.version()});

for(const planQuality of [false,true]){
 test(`#201 B: a hold opened after the plan's last day is released by a readiness declaration after it, recorded with nothing planned; the new plan applies the floor (planQuality ${planQuality})`,()=>{
  const t=enrolled({planQuality}),end=lastDay(t),h=addDays(end,1),rd=addDays(end,2);
  t.set(h,'11:00');
  const hold=t.submit({kind:'NOT_FEELING_100',eligibility:ELIG(h),wellbeing:CHEST});
  assert.equal(hold.status,'CLINICAL_HUMAN_REQUIRED');assert.equal(facts(t,'CLINICAL_HOLD').length,1);
  // Only the declaration releases: a new plan, or time, alone never does.
  t.set(rd,'09:00');
  const early=restart(t,rd);assert.equal(early.status,'CLINICAL_HUMAN_REQUIRED','a new plan alone does not release');assert.deepEqual(early.missingInputs,['readiness']);
  assert.equal(view(t)?.state,'BLOCKED');
  const programBefore=t.doc().program.hash;
  t.set(rd,'10:00');
  const r=t.submit({kind:'READINESS_DECLARATION',...readiness(rd)});
  assert.equal(r.status,'KEEP',`${r.status} ${r.decision?.reason??''}`);assert.equal(r.action,'READINESS_RESTART');
  assert.notEqual(r.decision?.reason,CHRONOLOGY);assert.match(r.decision?.reason??'',/plan has ended, so nothing is planned on it/);
  assert.equal(t.doc().program.hash,programBefore,'nothing is planned on the ended plan');
  const ready=facts(t,'READINESS_DECLARED');assert.equal(ready.length,1,'the declaration is recorded');
  assert.equal(ready[0].eventId,r.eventId);
  assert.ok([].concat(ready[0].readiness.hold).some(x=>x.eventId===facts(t,'CLINICAL_HOLD')[0].eventId),'bound to the hold on record');
  assert.notEqual(view(t)?.state,'BLOCKED','the hold is released');
  const p=restart(t,rd);assert.equal(p.status,'PROPOSED',JSON.stringify(p));
  const rs=t.doc().program.canonical.restart;
  assert.equal(rs.readinessEventId,r.eventId,'the new plan is made from the declaration');assert.equal(rs.minimumClass,'MODERATE','the floor after a clinical hold (C-Q08-2)');assert.equal(rs.fromRecord,true);
 });
 test(`#201 C: a hold opened in the plan's last week that outlives the plan is released after the end the same way (planQuality ${planQuality})`,()=>{
  const t=enrolled({planQuality}),end=lastDay(t),h=addDays(end,-1),rd=addDays(end,1);
  t.set(h,'11:00');assert.equal(t.submit({kind:'NOT_FEELING_100',eligibility:ELIG(h),wellbeing:CHEST}).status,'CLINICAL_HUMAN_REQUIRED');
  t.set(rd,'09:00');assert.equal(restart(t,rd).status,'CLINICAL_HUMAN_REQUIRED','a new plan alone does not release');
  t.set(rd,'10:00');
  const r=t.submit({kind:'READINESS_DECLARATION',...readiness(rd)});
  assert.equal(r.status,'KEEP',`${r.status} ${r.decision?.reason??''}`);assert.equal(r.action,'READINESS_RESTART');
  assert.equal(facts(t,'READINESS_DECLARED').length,1);assert.notEqual(view(t)?.state,'BLOCKED');
  assert.equal(restart(t,rd).status,'PROPOSED');
  const rs=t.doc().program.canonical.restart;assert.equal(rs.readinessEventId,r.eventId);assert.equal(rs.minimumClass,'MODERATE');
 });
}

test('#201: a sport not declared ready after the end stays out of the new plan (C-Q08-2), and the declaration says so',()=>{
 const t=enrolled(),end=lastDay(t),h=addDays(end,1),rd=addDays(end,2);
 t.set(h,'11:00');t.submit({kind:'NOT_FEELING_100',eligibility:ELIG(h),wellbeing:CHEST});
 t.set(rd,'10:00');const d=readiness(rd);d.readiness.sports.STRENGTH={ready:false};
 const r=t.submit({kind:'READINESS_DECLARATION',...d});
 assert.equal(r.status,'KEEP');assert.match(r.decision.reason,/strength stays out until you tell us you are ready/);
 assert.equal(restart(t,rd).status,'PROPOSED');
 assert.deepEqual(t.doc().program.canonical.restart.notReady,['STRENGTH']);
});

test('#201: after the end, a declaration that fails the readiness restart\'s checks keeps the hold, records nothing and leaves no new plan',()=>{
 const t=enrolled(),end=lastDay(t),h=addDays(end,1),rd=addDays(end,2);
 t.set(h,'11:00');t.submit({kind:'NOT_FEELING_100',eligibility:ELIG(h),wellbeing:CHEST});
 const sign=readiness(rd);sign.readiness.warningSigns={...sign.readiness.warningSigns,chestPainPressureOrTightness:true};
 const noneReady=readiness(rd);noneReady.readiness.sports={RUN:{ready:false},STRENGTH:{ready:false}};
 for(const [what,review,level] of [['the same-day screen answered before the hold',{kind:'READINESS_DECLARATION',...readiness(h)},null],
  ['a warning sign answered yes in it',{kind:'READINESS_DECLARATION',...sign},'URGENT_CARE_ADVISED'],
  ['a screen not answered today',{kind:'READINESS_DECLARATION',...readiness(rd),eligibility:ELIG(addDays(rd,-3))},null],
  ['no sport declared ready',{kind:'READINESS_DECLARATION',...noneReady},null]]){
  t.set(what.startsWith('the same-day')?h:rd,what.startsWith('the same-day')?'12:00':'10:00');
  const r=t.submit(review);
  assert.equal(r.status,'CLINICAL_HUMAN_REQUIRED',`${what}: ${r.status} ${r.decision?.reason??''}`);
  if(level)assert.equal(r.decision?.guidance?.level,level,what+': the sign sets the level');
  assert.equal(facts(t,'READINESS_DECLARED').length,0,what+': nothing released');
  assert.equal(view(t)?.state,'BLOCKED',what);
 }
 t.set(rd,'11:00');assert.equal(restart(t,rd).status,'CLINICAL_HUMAN_REQUIRED');
});

test('#201: unchanged: a readiness declaration before day 1 releases nothing; after the end with no hold on record it is the chronology HOLD',()=>{
 const t=enrolled();t.set('2026-11-14','11:00');
 t.submit({kind:'NOT_FEELING_100',eligibility:ELIG('2026-11-14'),wellbeing:CHEST});
 t.set('2026-11-15','10:00');
 const pre=t.submit({kind:'READINESS_DECLARATION',...readiness('2026-11-15')});
 assert.equal(pre.status,'CLINICAL_HUMAN_REQUIRED','before day 1 the hold is kept');assert.equal(facts(t,'READINESS_DECLARED').length,0);
 t.set('2026-11-16','09:00');assert.equal(view(t)?.state,'BLOCKED','day 1 is still the safety pause');
 const u=enrolled(),rd=addDays(lastDay(u),2);u.set(rd,'10:00');
 const none=u.submit({kind:'READINESS_DECLARATION',...readiness(rd)});
 assert.equal(none.status,'HOLD');assert.equal(none.decision?.reason,CHRONOLOGY);assert.equal(facts(u,'READINESS_DECLARED').length,0);
});

test('#201: after a release recorded after the end, a later clinical answer after the end still takes its clinical route (never "the plan is older than your record")',()=>{
 const t=enrolled(),end=lastDay(t),h=addDays(end,1),rd=addDays(end,2),later=addDays(end,5);
 t.set(h,'11:00');t.submit({kind:'NOT_FEELING_100',eligibility:ELIG(h),wellbeing:CHEST});
 t.set(rd,'10:00');assert.equal(t.submit({kind:'READINESS_DECLARATION',...readiness(rd)}).status,'KEEP');
 t.set(later,'10:00');
 const brk=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(later),interruption:{startedAt:addDays(later,-1)+'T08:00:00-03:00',reasonCategory:'INJURY',clinicalReason:true}});
 assert.equal(brk.status,'CLINICAL_HUMAN_REQUIRED',`${brk.status} ${brk.decision?.reason??''}`);
 assert.equal(view(t)?.state,'BLOCKED','a new hold');
 const plain=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(later)});
 assert.equal(plain.status,'CLINICAL_HUMAN_REQUIRED','the new hold stands');
});

test('QRE P3-4: outside the plan an integrity refusal keeps its own reason, as on a day of the plan',()=>{
 const sp=spy(S),t=enrolled({engine:sp.engine}),P0=t.doc().program,inside=addDays(P0.weeks.at(-1).startDate,2),past=addDays(lastDay(t),9);
 t.set(inside,'11:00');t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(inside)});
 assert.ok(t.doc().reference,'a reference state is kept');
 const brk=d=>({kind:'WEEKLY_REVIEW',eligibility:ELIG(d),interruption:{startedAt:addDays(d,-1)+'T08:00:00-03:00',reasonCategory:'INJURY',clinicalReason:true}});
 t.set(past,'11:00');t.submit(brk(past));
 const c=sp.calls.filter(x=>x.op==='evaluate').at(-1),P=c.program,I=c.input,bad={...I.referenceState,hash:'0'.repeat(64)};
 const out=S.evaluateProgram(P,{...I,referenceState:bad});
 const inPlan=S.evaluateProgram(P,{...I,referenceState:bad,weekIndex:P.weeks.length-1,asOf:inside+'T11:00:00-03:00',eligibility:ELIG(inside)});
 assert.equal(inPlan.status,'HOLD');assert.equal(out.status,'HOLD');
 assert.equal(out.reason,inPlan.reason,'the integrity reason, not the chronology message');assert.notEqual(out.reason,CHRONOLOGY);
});
