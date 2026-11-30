// Probe 7 (FD-10, FD-8): the catalogue's same-intent substitutes (frozen, exported) against what the engine's decision accepts for each,
// and the strength difference of the accepted proposal. Synthetic athlete A, fresh deterministic athlete per candidate (memory stores).
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,ELIG,addDays}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
const {substitutesFor}=await import(R+'CoachingCore/src/r6-catalogue.mjs');
const {repertoireAuthority}=await import(R+'CoachingCore/src/r7b-repertoire.mjs');
const mk=()=>{let seq=0;const t=athlete({newId:p=>`${p}_${String(++seq).padStart(6,'0')}`,id:'probe-7',weeks:8});t.enroll();return t;};
const ask=(t,to)=>{const p=t.doc().program,s=p.weeks[0].sessions.find(x=>x.sport==='STRENGTH'),ex=s.prescription.exercises[0];t.set(addDays(s.date,-1),'10:00');
 const r=t.submit({kind:'EXERCISE_SUBSTITUTION',eligibility:ELIG(addDays(s.date,-1)),substitution:{exerciseId:ex.id,reason:'NONCLINICAL_DISCOMFORT_OR_PREFERENCE',nonclinicalConfirmed:true,...(to?{to}:{})}});
 const d=t.doc().decisions.at(-1);return {s,ex,r,d,pending:t.doc().pending,t};};
const base=mk(),p0=base.doc().program,s0=p0.weeks[0].sessions.find(x=>x.sport==='STRENGTH'),x0=s0.prescription.exercises[0],c=p0.canonical;
console.log('exercise',x0.id,'role',x0.role,'pattern',x0.pattern,'equipment',JSON.stringify(c.athlete.equipment),'experience',c.athlete.strengthExperience);
const list=substitutesFor(x0.id,{equipment:c.athlete.equipment,experience:c.athlete.strengthExperience,known:(c.athlete.knownExercises??[]).filter(k=>k.familiar!==false),role:x0.role,auth:repertoireAuthority()});
console.log('catalogue substitutesFor:',list.length,'→',list.map(e=>e.id+(e.stimulusChange?'(stimulus≠)':'')).join(', '));
const auto=ask(mk());console.log('engine, no target:',auto.d.status,auto.d.action,'→ chooses:',String(auto.d.reason).slice(0,120));
for(const e of list){const a=ask(mk(),e.id);console.log('  to='+e.id.padEnd(24),'→',a.d.status.padEnd(7),a.d.action,a.pending?'(proposal waits for the athlete)':'',a.d.status==='ASK'?'| '+String(a.d.reason).slice(0,140):'');}
// FD-8: strength diff of the engine's own proposal (no target), in force vs proposal, sessions ahead.
const {pending,t}=auto;if(pending){const before=new Map(t.doc().program.weeks.flatMap(w=>w.sessions).map(s=>[s.id,s]));let n=0,shown=0;
 for(const s of pending.proposal.weeks.flatMap(w=>w.sessions).filter(s=>s.sport==='STRENGTH')){const b=before.get(s.id);const ids=x=>(x?.prescription?.exercises??[]).map(e=>e.id+':'+e.sets+'x'+(e.reps??'-')+'@'+e.load?.mode).join(' ');
  if(ids(b)!==ids(s)){n++;if(shown++<3)console.log('  FD-8 diff',s.id,'\n    before:',ids(b),'\n    after: ',ids(s));}}
 console.log('  FD-8 strength sessions changed:',n,'| presentation().pending carries run sessions only:',Object.keys(t.it.presentation({actor:t.actor}).pending??{}).length);}
