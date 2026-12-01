// RepMile #160 engine replay (read-only; in-memory store; synthetic athlete; no personal data). "Não estou 100%" sent on the day of
// onboarding, before week 1 starts, through the real integration boundary (CoachingCore createIntegration -> custody -> engine), shaped as
// NotFeeling100ViewModel.makeRequest encodes it (the engine's own sign set, asked signs only, the screen answered "none applies").
// What does the engine answer, and with which explanation fields (status, action, reason, errors, missingInputs, recorded, view state)?
// Usage: node i160-hold-before-week1.mjs <repo root>
const ROOT=process.argv[2];
const {athlete,ELIG}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const {warningSignSet}=await import(ROOT+'/ios/Packages/CoachingPresentation/Facade/app-projections.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const addDay=(d,n=1)=>new Date(Date.parse(d+'T12:00:00Z')+n*86400000).toISOString().slice(0,10);
let failures=0;const check=(label,cond)=>{console.log(`  ${cond?'PASS':'FAIL'} ${label}`);if(!cond)failures++;};
const g=r=>r.decision?.guidance?.level??r.guidance?.level??null;
const allNo=signs=>Object.fromEntries(signs.map(k=>[k,false]));
const nf=(c,signs,intent,eligibility)=>({kind:'NOT_FEELING_100',wellbeing:{condition:c,warningSigns:signs,...(intent?{intent}:{})},...(eligibility?{eligibility}:{})});
const show=(t,r)=>{const s=t.api.status({actor:t.actor});return JSON.stringify({ok:r.ok,status:r.status,action:r.action,reason:r.reason??r.decision?.reason,
 errors:r.decision?.errors??r.errors,missing:r.decision?.missingInputs??r.missingInputs,guidance:g(r),recorded:r.recorded?.length??0,error:r.error?.code,view:s.state,hold:s.hold?.guidance?.level??null});};
function fresh(name){const t=athlete({newId,id:'i160-'+name,weeks:12});const e=t.enroll();if(!e.ok)throw new Error('enroll '+e.error?.code);
 return {t,start:t.doc().program.weeks[0].startDate,enrolledOn:new Date(t.clock-180*60000).toISOString().slice(0,10)};}
for(const c of ['MINOR_DISCOMFORT','MILD_ILLNESS','UNUSUAL_FATIGUE','NEED_REST']){const s=warningSignSet(c);
 for(const [label,dayOf] of [['enrolment day, before week 1',null],['day before week 1',d=>addDay(d,-1)],['first day of week 1',d=>d]]){
  {const {t,start,enrolledOn}=fresh('no'+c+label.length);const day=dayOf?dayOf(start):enrolledOn;if(dayOf)t.set(day,'08:00');
   const r=t.submit(nf(c,allNo(s.warningSigns),s.intents.at(-1),ELIG(day)));console.log(`${c}, ${label} (${day}), every sign "não", screen none applies ->`,show(t,r));
   if(label.startsWith('enrolment'))check(`${c} on the enrolment day: ok HOLD, view NEEDS_INPUT, nothing recorded (the answer #160 must show)`,r.ok===true&&r.status==='HOLD'&&t.api.status({actor:t.actor}).state==='NEEDS_INPUT'&&!(r.recorded?.length));}
  {const {t,start,enrolledOn}=fresh('cp'+c+label.length);const day=dayOf?dayOf(start):enrolledOn;if(dayOf)t.set(day,'08:00');const k=s.warningSigns.includes('chestPainPressureOrTightness')?'chestPainPressureOrTightness':s.warningSigns[0];
   const r=t.submit(nf(c,{...allNo(s.warningSigns),[k]:true},s.intents.at(-1),ELIG(day)));console.log(`${c}, ${label} (${day}), "${k}" sim, screen none applies ->`,show(t,r));
   if(label.startsWith('enrolment'))check(`${c} on the enrolment day, red flag: HOLD with NO clinical route (finding reported on #160)`,r.status==='HOLD'&&g(r)===null);}}}
console.log(failures?`FAILURES ${failures}`:'ALL PASS');process.exit(failures?1:0);
