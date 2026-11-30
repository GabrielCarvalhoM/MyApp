// Probe 3 (FD-6): does an athlete-stated race start time survive the frozen intake into the plan? Read-only.
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,athleteA}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const t=athlete({newId,id:'probe-3',weeks:8});
const intake=athleteA({weeks:8,id:'probe-3'});
intake.athlete.goals.run.event={...intake.athlete.goals.run.event,timeGoalMinutes:44.5,startTime:'07:00'};
const en=t.enroll(intake);console.log('enroll ok',en.ok,en.error?.code??'');
const p=t.doc().program;
console.log('goal.run.event',JSON.stringify(p.goal?.run?.event));
console.log('canonical event',JSON.stringify(p.canonical?.athlete?.event??p.canonical?.goals?.event??null));
const race=p.weeks.flatMap(w=>w.sessions).find(s=>s.role==='RACE');
console.log('race session turn',race.turn,'prescription.event',JSON.stringify(race.prescription.event));
const v=t.it.presentation({actor:t.actor});console.log('presentation.readings.runCalibration.goal',JSON.stringify(v.readings?.runCalibration?.goal??null));
console.log('any startTime in program JSON:',JSON.stringify(p).includes('startTime'));
