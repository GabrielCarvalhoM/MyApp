// REPMILE #161 C1/C4 and #193 (safety, release blockers; SSCTR-I161-R1 conditions C1, C2, C4): a review whose only fault is its date takes every
// clinical route a review on a day of the plan takes, never the chronology HOLD. Before week 1 (C1) and after the plan's last week (#193, C2):
// a clinical eligibility flag answered yes, a declared break whose reason screens clinical, and a warning sign answered yes give the same status,
// guidance level and reason as the same answer on a day of the plan. The clinical hold persists until a readiness declaration on a day of the plan
// (C4). No new clinical rule: the routes are the existing ones (signRoute, the eligibility gate, the interruption-reason screen). A malformed
// review still decides nothing (QRE-AIF-01, QRE-CORE-R2-01). Through the real integration boundary, synthetic athletes, both rule views.
// The behaviour tests failed first on REPMILE-COACHINGCORE-V1-I161-REDFLAG-AMENDMENT-8 (failing-first-amendment-9.txt).
// AMENDMENT-10 (#202 = SSCTR-I161-R2 C3b, QRE P2-1; QRE P2-2): every route also keeps the record a day of the plan keeps (actualLedger parity: the
// session reports the review carries, the clinical hold and the declared break; CCP-79 item 5, CF-OBS-1), and a clinical break sent without an
// eligibility screen outside the plan keeps the break (the HOLD there, the ASK on a day of the plan), so the next review reads its clinical screen.
// Those tests failed first on AMENDMENT-9 (failing-first-amendment-10.txt).
import test from 'node:test';
import assert from 'node:assert/strict';
import {athlete,ELIG,S,spy,readiness,addDays} from './v1int-helpers.mjs';

const CHEST={condition:'MILD_ILLNESS',warningSigns:{chestPainPressureOrTightness:true}};
const NO_SIGN={condition:'MINOR_INJURY',warningSigns:{painThatChangesMovement:false}};
const CHRONOLOGY='Review contract or chronology failed validation';
const route=o=>({status:o.status,level:o.decision?.guidance?.level??null,reason:o.decision?.reason??null,signs:o.decision?.warningSigns??null});
const view=t=>t.api.plan({actor:t.actor}).view;
const executable=v=>(v?.week?.sessions??[]).filter(s=>s.executable).length;
let n=0;
/** An athlete enrolled on `enrolledOn` (the plan starts the next Monday when enrolled on 2026-11-14), the clock set to `day`. */
function at(day,{planQuality=false,enrolledOn=day}={}){
 const t=athlete({id:`i161c-${++n}-${planQuality}`,start:enrolledOn+'T10:00:00-03:00',planQuality});t.enroll();t.set(day,'11:00');return t;
}
const program=t=>t.doc().program;
const lastDay=t=>addDays(program(t).weeks.at(-1).startDate,6);
/** What the record keeps after a review (AMENDMENT-10 parity): the sessions reported, and the kinds of facts, sorted. */
const ledgerOf=t=>({sessions:t.rows().filter(o=>!o.fact&&o.sessionId).map(o=>o.sessionId).sort(),facts:t.rows().filter(o=>o.fact).map(o=>o.fact).sort()});
/** Two session reports of the plan's second-to-last week, in the past on both days compared. */
const reports=t=>t.sessions(program(t).weeks.length-2).slice(0,2).map(s=>t.form(s));

// The answers the app can send with a clinical meaning and no warning sign (C1 a: the eligibility screen; C1 b: a declared break).
const CASES=[
 ['eligibility injury answered yes (Not feeling 100%)',d=>({kind:'NOT_FEELING_100',eligibility:{...ELIG(d),status:undefined,injury:true},wellbeing:NO_SIGN})],
 ['eligibility pain answered yes (weekly review)',d=>({kind:'WEEKLY_REVIEW',eligibility:{...ELIG(d),status:undefined,pain:true}})],
 ['eligibility status PAIN_OR_INJURY (unavailable day)',d=>({kind:'UNAVAILABLE_DAY',eligibility:{...ELIG(d),status:'PAIN_OR_INJURY'}})],
 ['break with a clinical reason category (injury)',d=>({kind:'WEEKLY_REVIEW',eligibility:ELIG(d),interruption:{startedAt:addDays(d,-1)+'T08:00:00-03:00',reasonCategory:'INJURY',clinicalReason:true}})],
 ['break with an illness reason category',d=>({kind:'WEEKLY_REVIEW',eligibility:ELIG(d),interruption:{startedAt:addDays(d,-1)+'T08:00:00-03:00',reasonCategory:'ILLNESS'}})],
 ['break whose free text is clinical (hurt, doctor)',d=>({kind:'WEEKLY_REVIEW',eligibility:ELIG(d),interruption:{startedAt:addDays(d,-1)+'T08:00:00-03:00',reason:'I hurt my knee and a doctor told me to stop'}})],
 ['chest pain answered yes with an injury flag (the sign sets the level)',d=>({kind:'NOT_FEELING_100',eligibility:{...ELIG(d),status:undefined,injury:true},wellbeing:CHEST})],
];

for(const planQuality of [false,true]){
 for(const [what,review] of CASES)test(`C1: before week 1, ${what} takes the start day's clinical route (planQuality ${planQuality})`,()=>{
  const before=at('2026-11-14',{planQuality}),onStart=at('2026-11-16',{planQuality});
  assert.ok('2026-11-14'<program(before).startDate,'the review is before week 1');assert.equal(program(onStart).startDate,'2026-11-16');
  const rs=onStart.submit(review('2026-11-16')),rb=before.submit(review('2026-11-14'));
  assert.equal(rs.status,'CLINICAL_HUMAN_REQUIRED','the start-day reference is clinical');
  assert.deepEqual(route(rb),route(rs),`before week 1: ${rb.status} ${rb.decision?.reason??''}`);
  assert.notEqual(rb.decision?.reason,CHRONOLOGY);
  assert.deepEqual(ledgerOf(before),ledgerOf(onStart),'the record keeps what the start day keeps');
  assert.equal(view(before)?.state,'BLOCKED','the plan view is the safety pause');assert.equal(executable(view(before)),0);
 });
 for(const [what,review] of CASES)test(`#193: after the plan's last week, ${what} takes the clinical route of a day of the plan (planQuality ${planQuality})`,()=>{
  const ref=at('2026-11-14',{planQuality}),after=at('2026-11-14',{planQuality});
  const inside=addDays(program(ref).weeks.at(-1).startDate,2),past=addDays(lastDay(after),9);
  ref.set(inside,'11:00');after.set(past,'11:00');
  const rr=ref.submit({...review(inside),observations:reports(ref)}),ra=after.submit({...review(past),observations:reports(after)});
  assert.equal(rr.status,'CLINICAL_HUMAN_REQUIRED','the reference inside the plan is clinical');
  assert.deepEqual(route(ra),route(rr),`after the plan: ${ra.status} ${ra.decision?.reason??''}`);
  assert.notEqual(ra.decision?.reason,CHRONOLOGY);
  assert.equal(ledgerOf(ref).sessions.length,2,'the reference records the two reports');
  assert.deepEqual(ledgerOf(after),ledgerOf(ref),'#202: the session reports, the hold and the break are recorded as on a day of the plan');
 });
}

test('#193: a warning sign answered yes after the plan\'s last week takes the clinical route of a day of the plan (URGENT_CARE_ADVISED kept)',()=>{
 const ref=at('2026-11-14'),after=at('2026-11-14');
 const inside=addDays(program(ref).weeks.at(-1).startDate,2),past=addDays(lastDay(after),9);
 ref.set(inside,'11:00');after.set(past,'11:00');
 const rr=ref.submit({kind:'NOT_FEELING_100',eligibility:ELIG(inside),wellbeing:CHEST,observations:reports(ref)}),ra=after.submit({kind:'NOT_FEELING_100',eligibility:ELIG(past),wellbeing:CHEST,observations:reports(after)});
 assert.equal(rr.status,'CLINICAL_HUMAN_REQUIRED');assert.equal(rr.decision?.guidance?.level,'URGENT_CARE_ADVISED');
 assert.deepEqual(route(ra),route(rr));
 assert.equal(ledgerOf(ref).sessions.length,2);assert.deepEqual(ledgerOf(after),ledgerOf(ref),'#202: the sign route records the session reports');
});

// QRE P2-2: the case of CASES sent with no eligibility screen. On a day of the plan it is the ASK for the screen, which keeps the declared break; outside
// the plan it is the chronology HOLD, which now keeps the break too, so the review that follows reads the break and its clinical screen.
const NO_SCREEN=['break with a clinical reason category (injury) and no eligibility screen',d=>({kind:'RETURN_AFTER_PAUSE',interruption:{startedAt:addDays(d,-1)+'T08:00:00-03:00',reasonCategory:'INJURY',clinicalReason:true}})];
for(const planQuality of [false,true])test(`QRE P2-2: ${NO_SCREEN[0]}, before week 1 or after the plan, keeps the break as the start day's ASK does; the next review routes it clinically (planQuality ${planQuality})`,()=>{
 const onStart=at('2026-11-16',{planQuality}),rs=onStart.submit(NO_SCREEN[1]('2026-11-16'));
 assert.equal(rs.status,'ASK','on a day of the plan the screen is asked');
 const before=at('2026-11-14',{planQuality}),after=at('2026-11-14',{planQuality}),past=addDays(lastDay(after),9);after.set(past,'11:00');
 for(const [t,d,next] of [[before,'2026-11-14','2026-11-17'],[after,past,addDays(past,1)]]){
  const r=t.submit(NO_SCREEN[1](d));
  assert.equal(r.status,'HOLD',`${d}: ${r.status} ${r.decision?.reason??''}`);assert.equal(r.decision?.reason,CHRONOLOGY);
  assert.deepEqual(ledgerOf(t).facts,ledgerOf(onStart).facts,`${d}: the break is kept as on the start day`);
  assert.ok(t.rows().some(o=>o.fact==='INTERRUPTION_DECLARED'),'the declared break is on the record');
  t.set(next,'11:00');const w=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(next)});
  assert.equal(w.status,'CLINICAL_HUMAN_REQUIRED',`${next}: the next review reads the kept break: ${w.status} ${w.decision?.reason??''}`);
  assert.equal(view(t)?.state,'BLOCKED');assert.equal(executable(view(t)),0,'nothing is planned');
 }
});

test('parity: without a clinical answer, a review before week 1 or after the plan is answered exactly as before (the chronology HOLD)',()=>{
 for(const [day,shift] of [['2026-11-14',0],[null,9]]){
  const t=at('2026-11-14');const d=day??addDays(lastDay(t),shift);t.set(d,'11:00');
  for(const review of [{kind:'NOT_FEELING_100',eligibility:ELIG(d),wellbeing:NO_SIGN},{kind:'WEEKLY_REVIEW',eligibility:ELIG(d),interruption:{startedAt:addDays(d,-1)+'T08:00:00-03:00',reasonCategory:'TRAVEL',nonclinical:true}},{kind:'WEEKLY_REVIEW'}]){
   const r=t.submit(review);assert.equal(r.status,'HOLD',`${d} ${review.kind}: ${r.status} ${r.decision?.reason??''}`);assert.equal(r.decision?.reason,CHRONOLOGY);
  }
 }
});

test('C4: the clinical hold opened before week 1 persists (day 1 BLOCKED, URGENT kept; a second review before the start keeps it) and a readiness declaration on day 1 releases it',()=>{
 const t=at('2026-11-14');
 const r=t.submit({kind:'NOT_FEELING_100',eligibility:ELIG('2026-11-14'),wellbeing:CHEST});
 assert.equal(r.status,'CLINICAL_HUMAN_REQUIRED');assert.equal(r.decision?.guidance?.level,'URGENT_CARE_ADVISED');
 assert.ok(t.doc().rows.some(x=>x?.fact==='CLINICAL_HOLD'),'the clinical hold is on the record');
 t.set('2026-11-15','09:00');
 const again=t.submit({kind:'NOT_FEELING_100',eligibility:ELIG('2026-11-15'),wellbeing:NO_SIGN});
 assert.equal(again.status,'CLINICAL_HUMAN_REQUIRED','a second review before the start, with no sign, keeps the hold');
 t.set('2026-11-16','09:00');
 const day1=view(t);assert.equal(day1?.state,'BLOCKED','day 1 is the safety pause');assert.equal(executable(day1),0);
 assert.equal(day1?.hold?.clinicalGuidance?.level??day1?.hold?.guidance?.level,'URGENT_CARE_ADVISED','the urgent level is kept on day 1');
 const ready=t.submit({kind:'READINESS_DECLARATION',...readiness('2026-11-16')});
 assert.notEqual(ready.status,'CLINICAL_HUMAN_REQUIRED',`the declaration on day 1 releases: ${ready.status} ${ready.decision?.reason??''}`);
 assert.notEqual(view(t)?.state,'BLOCKED','the plan resumes');
});

test('QRE-AIF-01 / QRE-CORE-R2-01: a malformed review still decides nothing, before week 1 or after the plan, whatever clinical answer it carries',()=>{
 const sp=spy(S),t=athlete({id:'i161c-malformed',start:'2026-11-14T10:00:00-03:00',engine:sp.engine});t.enroll();
 t.submit({kind:'WEEKLY_REVIEW',eligibility:{...ELIG('2026-11-14'),status:undefined,injury:true},interruption:{startedAt:'2026-11-13T08:00:00-03:00',reasonCategory:'INJURY',clinicalReason:true},wellbeing:CHEST});
 const c=sp.calls.find(x=>x.op==='evaluate');const P=c.program,I=c.input;
 assert.equal(S.evaluateProgram(P,I).status,'CLINICAL_HUMAN_REQUIRED','the well-formed review routes clinically');
 const end=addDays(P.weeks.at(-1).startDate,6),inside=addDays(P.weeks[1].startDate,2);
 for(const [what,mod] of [['a week index that is not an integer',{weekIndex:-1.5}],['a week index as a string',{weekIndex:'-1'}],['no week index',{weekIndex:null}],
  ['a week index past the plan while the date is before it',{weekIndex:999}],['no asOf',{asOf:undefined}],['no event id',{event:{...I.event,id:undefined}}],['a wrong contract version',{version:'R6-REVIEW-0'}],
  ['a week index past the plan while the date is inside it',{weekIndex:P.weeks.length,asOf:inside+'T09:00:00-03:00'}],
  ['after the plan, a week index that is not an integer',{weekIndex:P.weeks.length+0.5,asOf:addDays(end,9)+'T09:00:00-03:00'}]]){
  const r=S.evaluateProgram(P,{...I,...mod});
  assert.equal(r.status,'HOLD',`${what}: ${r.status} ${r.reason}`);assert.equal(r.reason,CHRONOLOGY);
 }
 const past=S.evaluateProgram(P,{...I,weekIndex:P.weeks.length,asOf:addDays(end,9)+'T09:00:00-03:00'});
 assert.equal(past.status,'CLINICAL_HUMAN_REQUIRED','the same well-formed review after the plan routes clinically');
});
