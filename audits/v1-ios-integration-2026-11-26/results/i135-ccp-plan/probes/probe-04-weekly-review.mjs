// Probe 4 (FD-7): what a closed week's review leaves on record (codes vs English text). Read-only, synthetic athlete A.
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,at,ELIG,addDays}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const t=athlete({newId,id:'probe-4',weeks:8});t.enroll();
const p=t.doc().program,w0=p.weeks[0];
const sun=addDays(w0.startDate,6);t.set(sun,'20:00');
const obs=t.sessions(0).map(s=>({...t.form(s),observedAt:at(s.date,'07:40')}));
const r=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(sun),observations:obs});
console.log('submit',r.ok,r.error?.code??'');
const doc=t.doc(),d=doc.decisions.at(-1);
console.log('record decision keys:',Object.keys(d).sort().join(','));
console.log('record decision:',JSON.stringify({kind:d.kind,status:d.status,action:d.action,reason:d.reason,planValidity:d.planValidity,adoption:d.adoption}).slice(0,700));
const pd=doc.program.decisions?.at(-1);console.log('program.decisions last keys:',pd?Object.keys(pd).sort().join(','):'none');
console.log('program.decisions last (trimmed):',JSON.stringify(pd??null).slice(0,1500));
const w1=doc.program.weeks[1];console.log('week1 status',w1.status,'gate',JSON.stringify(w1.progressionGate),'startAuthority',JSON.stringify(w1.startAuthority).slice(0,400));
console.log('week1 adaptations',JSON.stringify(w1.adaptations??[]).slice(0,300));
const h=t.api.history({actor:t.actor}).history;console.log('historyView decisions',JSON.stringify(h.decisions).slice(0,500));
