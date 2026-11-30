// Probe 5 (FD-4, FD-8): a missed key session the coach offers to move, and an unavailable strength day, through the real boundary. Read-only
// against the repository (synthetic athletes in memory stores).
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,ELIG,addDays,U}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const brief=s=>s?`${s.id} ${s.date} ${s.sport} ${s.role} key=${s.key} status=${s.status}${s.moved?' moved.from='+s.moved.from:''}${s.movedTo?' movedTo='+s.movedTo:''}`:'-';
// --- FD-4: miss a key session (strength FULL_A, key=true), the coach offers a move; accept.
{const t=athlete({newId,id:'probe-5a',weeks:8});t.enroll();
 const p=t.doc().program,key=p.weeks[0].sessions.find(s=>s.key&&s.sport==='STRENGTH');
 t.set(key.date,'21:00');
 const r=t.api.logStrength({actor:t.actor,clientRequestId:t.rid('miss'),expectedVersion:t.version(),eligibility:ELIG(key.date),sessionId:key.id,occurredOn:key.date,completed:false,response:U});
 console.log('FD-4 missed',key.id,'ok='+r.ok,'state='+r.view?.state,'pending=',JSON.stringify(r.view?.pending));
 const doc=t.doc();console.log('  record pending keys:',doc.pending?Object.keys(doc.pending).sort().join(','):'none','kind='+doc.pending?.kind,'key='+JSON.stringify(doc.pending?.key??null));
 if(doc.pending){for(const s of doc.pending.proposal.weeks[0].sessions.filter(s=>s.sport==='STRENGTH'))console.log('  proposal:',brief(s));
  const a=t.api.accept({actor:t.actor,decisionId:doc.pending.decisionId,expectedVersion:t.version()});console.log('  accept ok='+a.ok);
  for(const s of t.doc().program.weeks[0].sessions.filter(s=>s.sport==='STRENGTH'))console.log('  in force:',brief(s));
  const v=t.api.plan({actor:t.actor}).view;for(const s of v.week.sessions.filter(s=>s.sport==='STRENGTH'))console.log('  planView:',s.id,s.date,s.role,'status='+s.status,'keys='+Object.keys(s).join(','));}
}
// --- FD-8: an unavailable strength day ahead → proposal; the structural difference between the plan in force and the proposal.
{const t=athlete({newId,id:'probe-5b',weeks:8});t.enroll();
 const p=t.doc().program;t.set(p.startDate,'08:00');
 const target=p.weeks[0].sessions.find(s=>s.sport==='STRENGTH'&&s.key);
 const r=t.api.updateAvailability({actor:t.actor,clientRequestId:t.rid('ua'),expectedVersion:t.version(),eligibility:ELIG(p.startDate),unavailableDates:[target.date]});
 console.log('FD-8 unavailable',target.date,'ok='+r.ok,'state='+r.view?.state);
 const doc=t.doc();if(!doc.pending){console.log('  no pending; last decision',JSON.stringify(doc.decisions.at(-1)).slice(0,300));}
 else{const before=new Map(doc.program.weeks.flatMap(w=>w.sessions).map(s=>[s.id,s])),after=doc.pending.proposal.weeks.flatMap(w=>w.sessions);
  const ex=s=>(s?.prescription?.exercises??[]).map(e=>`${e.id}:${e.sets}x${e.reps??'-'}@${e.load?.mode}${e.load?.value!=null?e.load.value:''}`).join(' ');
  let n=0;for(const s of after){const b=before.get(s.id);if(JSON.stringify(b?.prescription)!==JSON.stringify(s.prescription)||b?.status!==s.status||b?.date!==s.date){if(n++<8)console.log('  diff',s.id,s.sport,'before['+(b?.status)+' '+b?.date+' '+b?.role+' '+ex(b)+']','after['+s.status+' '+s.date+' '+s.role+' '+ex(s)+']');}}
  console.log('  changed sessions:',n);
  const pres=t.it.presentation({actor:t.actor});console.log('  presentation().pending run sessions:',pres.pending?Object.keys(pres.pending).length:null,'(strength rows: not in presentation)');
  const d=t.api.decision({actor:t.actor,decisionId:doc.pending.decisionId}).decision;console.log('  decision',d.kind,d.status,d.action,'reason:',String(d.reason).slice(0,200));}
}
