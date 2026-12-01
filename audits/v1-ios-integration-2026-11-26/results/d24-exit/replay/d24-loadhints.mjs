// CCP-D24 (#125), SSCTR section 3 "verify whether loadHints can become a dose under the floor": the first-week strength rows of the same athlete,
// with a current declared goblet-squat dose (20 kg x 3 x 8, RIR 2), as a plain first plan and as a return from retention (MODERATE floor).
// Usage: node d24-loadhints.mjs <repo root>
const R=process.argv[2];const {athlete,athleteA}=await import(R+'/CoachingCore/test/v1int-helpers.mjs');const {READINESS_SIGNS}=await import(R+'/CoachingCore/src/v1-f08.mjs');
const NO=Object.fromEntries(READINESS_SIGNS.map(k=>[k,false])),C={COACHING:true,HEALTH_SIGNALS:true,LEARNING:true};
const withDose=i=>{i.athlete.knownExercises=[{id:'goblet-squat',familiar:true,current:true,tolerated:true,observedAt:'2026-11-10T08:00:00-03:00',sets:3,reps:8,rir:2,load:{value:20,unit:'KG',convention:'TOTAL'}}];return i;};
for(const mode of ['plain first plan','return from retention']){const id='lh-'+mode.split(' ')[0],t=athlete({id,weeks:8}),i=withDose(athleteA({weeks:8,id}));let a;
 if(mode.startsWith('plain'))a=t.it.enroll({actor:t.actor,intake:i,consents:C});else{const h=JSON.parse(JSON.stringify(i));h.athlete.eligibility.pain=true;t.it.enroll({actor:t.actor,intake:h,consents:C});
  a=t.it.enroll({actor:t.actor,intake:i,consents:C,retentionReturn:{readiness:{warningSigns:{...NO},declaredRecovered:true,sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}}}});}
 const p=t.doc().program,rows=p.weeks.flatMap(w=>w.sessions.filter(s=>s.sport==='STRENGTH'&&s.prescription).flatMap(s=>s.prescription.exercises.filter(e=>e.id==='goblet-squat').map(e=>`w${w.index}:${e.load.mode}${e.load.value!=null?'='+e.load.value:''}`)));
 console.log(`${mode.padEnd(22)} ${a.status} known=${p.capability.strength.known.map(e=>e.id).join(',')||'-'} returnFloor=${!!p.capability.strength.returnFloor} loadHints=${JSON.stringify(p.capability.strength.loadHints)}\n  goblet-squat rows: ${rows.slice(0,8).join(' ')}`);}
