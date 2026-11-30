// Probe 8 (FD-10): after one accepted substitution (goblet-squat → kb-goblet-squat), the catalogue list for the new exercise against the engine.
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,ELIG,addDays}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
const {substitutesFor}=await import(R+'CoachingCore/src/r6-catalogue.mjs');
const {repertoireAuthority}=await import(R+'CoachingCore/src/r7b-repertoire.mjs');
const sub=(t,exerciseId,to)=>{const s=t.doc().program.weeks[0].sessions.find(x=>x.sport==='STRENGTH');t.set(addDays(s.date,-1),'10:00');
 return t.submit({kind:'EXERCISE_SUBSTITUTION',eligibility:ELIG(addDays(s.date,-1)),substitution:{exerciseId,reason:'NONCLINICAL_DISCOMFORT_OR_PREFERENCE',nonclinicalConfirmed:true,...(to?{to}:{})}});};
const mk=()=>{let seq=0;const t=athlete({newId:p=>`${p}_${String(++seq).padStart(6,'0')}`,id:'probe-8',weeks:8});t.enroll();sub(t,'goblet-squat','kb-goblet-squat');
 const pd=t.doc().pending;t.api.accept({actor:t.actor,decisionId:pd.decisionId,expectedVersion:t.version()});return t;};
const t0=mk(),c=t0.doc().program.canonical;
console.log('selections on record:',JSON.stringify(c.athlete.strengthSelections));
const list=substitutesFor('kb-goblet-squat',{equipment:c.athlete.equipment,experience:c.athlete.strengthExperience,known:(c.athlete.knownExercises??[]).filter(k=>k.familiar!==false),role:'MAIN',auth:repertoireAuthority()});
console.log('catalogue substitutesFor(kb-goblet-squat):',list.map(e=>e.id).join(', '));
for(const e of list){const t=mk();sub(t,'kb-goblet-squat',e.id);const d=t.doc().decisions.at(-1);console.log('  to='+e.id.padEnd(22),'→',d.status.padEnd(7),d.action,d.status==='ASK'?'| '+String(d.reason).slice(0,150):'');}
