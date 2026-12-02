// RepMile #147 B engine replay (read-only; in-memory store; synthetic athlete "Lucas" of OnboardingTests.lucasGolden; no personal data).
// Question: with the 09 turn chips gone, what does the FROZEN engine do with the turn fields the Swift contract still requires
// (`TrainingSchedule.runTurn/strengthTurn: String`)? Variants of the same intake, enrolled through the real boundary (createIntegration + api.mjs):
//   PM/AM (today's app: Noite/Manhã), "" / "" (what the app sends after #147 B: no shift asked), fields absent (what a CCP making them optional
//   would send). Cases: two sports with a shared day, run only, strength only; then a replanning (UNAVAILABLE_DAY on the shared day) and a restart.
// Usage: node i147-turnless-replay.mjs <repo root>
const ROOT=process.argv[2];
const {athlete,at}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
let failures=0;const check=(label,cond)=>{console.log(`  ${cond?'PASS':'FAIL'} ${label}`);if(!cond)failures++;};
const golden={"athlete":{"ageYears":32,"eligibility":{"assessedAt":"2026-10-24","clinicalConcern":false,"functionalLimitation":false,"illness":false,"injury":false,"pain":false,"persistentPain":false,"status":"NONCLINICAL_CONFIRMED"},"equipment":["BARBELL","RACK","BENCH","DUMBBELLS","MACHINES"],"exerciseRotationPreference":"COACH_DECIDES","goals":{"run":{"event":{"date":"2026-12-20","kind":"10K"},"kind":"RACE"},"strength":"STRENGTH"},"id":"i147-athlete","performanceAnchors":[{"date":"2026-10-18","distance":"5K","kind":"RACE_RESULT","measurement":"OFFICIAL","rpe":9,"seconds":1308,"tolerated":true}],"recent":{"longestRunMinutes":80,"runDaysPerWeek":4,"runMinutesPerWeek":200,"strengthDaysPerWeek":3},"runTrainingMonths":24,"specialPopulation":[],"strengthTrainingMonths":24},"schedule":{"longRunDay":5,"longRunMinutes":100,"runDays":[1,3,5,6],"runMinutes":60,"runTurn":"PM","strengthDays":[0,2,3],"strengthMinutes":55,"strengthTurn":"AM"},"startDate":"2026-10-26","weeks":8};
const clone=x=>JSON.parse(JSON.stringify(x));
// IntakeRequest as front A encodes it (Ports.swift intake(_:learning:)): version, synthetic custody, asOf, the plan offset, learning consent.
const envelope=a=>({version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:'2026-10-24',startDate:a.startDate,weeks:a.weeks,timezoneOffsetMinutes:-180,learningConsent:false,athlete:a.athlete,schedule:a.schedule});
const variants={'PM/AM':s=>({...s,runTurn:'PM',strengthTurn:'AM'}),'empty':s=>({...s,runTurn:'',strengthTurn:''}),'absent':s=>{const o={...s};delete o.runTurn;delete o.strengthTurn;return o;}};
const cases={
 'two sports, shared Thursday':a=>a,
 'run only':a=>{a.athlete.goals.strength='NONE';a.schedule.strengthDays=[];return a;},
 'strength only':a=>{a.athlete.goals.run={kind:'NONE'};a.schedule.runDays=[];return a;},
};
const shape=t=>{const d=t.doc(),p=d.program;return {state:t.api.status({actor:t.actor}).state,
 negotiation:(p.negotiation??p.intake?.negotiation??[]).map(n=>`${n.id}${n.blocking?'(blocking)':''}`),
 week0:p.weeks[0].sessions.map(s=>`${s.date} ${s.sport} ${s.role}${s.turn?' turn='+s.turn:''}${s.backToBackOrder!==undefined?' b2b='+s.backToBackOrder:''}${s.prescription?.family?' '+s.prescription.family:''}${s.prescription?.durationMinutes?' '+s.prescription.durationMinutes+'min':''}`),
 weekly:p.weeks.map(w=>w.sessions.filter(s=>s.status!=='REST').length).join(',')};};
const prescriptionKey=t=>JSON.stringify(t.doc().program.weeks.map(w=>w.sessions.map(s=>[s.date,s.sport,s.role,s.prescription?.family??null,s.prescription?.durationMinutes??null])));
for(const [cname,mk] of Object.entries(cases)){
 console.log(`\n== ${cname}`);const keys={};
 for(const [vname,v] of Object.entries(variants)){
  const a=mk(clone(golden));a.schedule=v(a.schedule);
  const t=athlete({newId,id:`i147-${cname.length}-${vname}`,weeks:8,start:'2026-10-24T12:00:00-03:00'});
  const r=t.api.onboard({actor:t.actor,intake:envelope(a),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:false},clientRequestId:'enroll-1'});
  const enrolled=t.it.read({actor:t.actor}).ok;
  console.log(`-- ${vname}: onboard ok=${r.ok} status=${r.status??''} enrolled=${enrolled}${enrolled?'':' '+JSON.stringify(r).slice(0,400)}`);
  // Strength only is held in the app (D05: the contract needs a long-run day among run days); the engine refuses it the same way whatever the
  // turns: the turn is not the cause.
  if(!enrolled){keys[vname]='REFUSED '+JSON.stringify(r.errors);check(`${cname} / ${vname}: refused only for the D05 long-run day, not for the turn`,
   cname==='strength only'&&JSON.stringify(r.errors)==='["schedule.longRunDay.mustBeChosenRunDay"]');continue;}
  const s=shape(t);console.log(JSON.stringify(s,null,1));keys[vname]=prescriptionKey(t);
  check(`${cname} / ${vname}: enrolled, not blocked (state ${s.state})`,s.state!=='BLOCKED'&&s.state!=='NEEDS_INPUT');
  check(`${cname} / ${vname}: no blocking negotiation`,!s.negotiation.some(n=>n.includes('(blocking)')));
  if(vname!=='PM/AM')check(`${cname} / ${vname}: no session carries a shift`,t.doc().program.weeks.every(w=>w.sessions.every(x=>!x.turn)));
  // SSCTR condition (01/12): the engine's shift negotiations stay inside the engine; no boundary answer the app reads carries them.
  if(vname!=='PM/AM'){const answers={onboard:r,plan:t.api.plan({actor:t.actor}),sessions:t.api.sessions({actor:t.actor}),presentation:t.it.presentation({actor:t.actor}),status:t.api.status({actor:t.actor})};
   const leaked=Object.entries(answers).filter(([,v])=>/SHARED_DAY_TURN_UNKNOWN|BACK_TO_BACK_CONFIRMATION|negotiation|backToBackOrder/.test(JSON.stringify(v))).map(([k])=>k);
   check(`${cname} / ${vname}: no answer the app reads (onboard, plan, sessions, presentation, status) carries a shift negotiation or the back-to-back order${leaked.length?' (leaked: '+leaked+')':''}`,leaked.length===0);}
  if(cname.startsWith('two')&&vname==='empty'){
   // Replanning: the shared Thursday of week 1 becomes unavailable (the app's "Toque e segure para mudar o dia").
   const thu=t.doc().program.weeks[0].sessions.find(x=>x.sport==='STRENGTH'&&t.doc().program.weeks[0].sessions.some(y=>y.sport==='RUN'&&y.date===x.date))?.date;
   t.clock=Date.parse(at('2026-10-26','08:00'));
   const u=t.it.submit({actor:t.actor,clientRequestId:'unavail-1',expectedVersion:t.version(),review:{kind:'UNAVAILABLE_DAY',changes:{unavailableDates:[thu]},eligibility:{status:'NONCLINICAL_CONFIRMED',assessedAt:'2026-10-26',pain:false,injury:false,illness:false,persistentPain:false,functionalLimitation:false,clinicalConcern:false}}});
   console.log(`-- replanning, ${thu} unavailable: ok=${u.ok} status=${u.status} action=${u.action??u.decision?.action} reason=${String(u.reason??u.decision?.reason??'').slice(0,200)} error=${u.error?.code??''}`);
   check('replanning on the shared day answers without an error',u.ok===true);
   const rs=t.api.restart({actor:t.actor,intake:envelope({...a,schedule:{...a.schedule,strengthDays:[0,3,5]}}),expectedVersion:t.version()});
   console.log(`-- restart with other days, turns "": ok=${rs.ok} ${rs.ok?'':JSON.stringify(rs.error).slice(0,200)}`);
   check('restart with "" turns answers ok',rs.ok===true);
  }
 }
 if(keys.empty&&keys.absent)check(`${cname}: "" and absent give the same plan (days, sports, roles, families, minutes)`,keys.empty===keys.absent);
 if(keys.empty&&keys['PM/AM'])console.log(`  INFO ${cname}: PM/AM vs "" plan identical? ${keys.empty===keys['PM/AM']}`);
}
console.log(failures?`\nFAILURES ${failures}`:'\nALL PASS');process.exit(failures?1:0);
