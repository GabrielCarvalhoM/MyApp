// Probe 6 (FD-4): a key run with a later easy run in its week; made unavailable (proposal: move) and, separately, missed (coach offer: move).
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,ELIG,at,U}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const brief=s=>`${s.id} ${s.date} ${s.role} key=${s.key} status=${s.status}${s.moved?' moved='+JSON.stringify(s.moved):''}${s.movedTo?' movedTo='+s.movedTo:''}`;
const pick=p=>{for(const w of p.weeks){const k=w.sessions.find(s=>s.sport==='RUN'&&s.key&&s.role!=='RACE'&&s.prescription&&w.sessions.some(x=>x.sport==='RUN'&&!x.key&&x.prescription&&x.date>s.date));if(k)return {w,k};}return null;};
for(const mode of ['UNAVAILABLE','MISSED']){
 const t=athlete({newId,id:'probe-6-'+mode,weeks:8});t.enroll();
 const p=t.doc().program,f=pick(p);if(!f){console.log('no candidate');continue;}
 console.log(mode,'week',f.w.index,'target',brief(f.k));
 let r;
 if(mode==='UNAVAILABLE'){t.set(f.w.startDate,'08:00');r=t.api.updateAvailability({actor:t.actor,clientRequestId:t.rid('ua'),expectedVersion:t.version(),eligibility:ELIG(f.w.startDate),unavailableDates:[f.k.date]});}
 else{t.set(f.k.date,'21:00');r=t.api.logRun({actor:t.actor,clientRequestId:t.rid('miss'),expectedVersion:t.version(),eligibility:ELIG(f.k.date),sessionId:f.k.id,occurredOn:f.k.date,completed:false,response:U});}
 const doc=t.doc();console.log('  ok='+r.ok,'state='+r.view?.state,'pending.kind='+doc.pending?.kind,'decision',JSON.stringify((({kind,status,action})=>({kind,status,action}))(doc.decisions.at(-1))));
 if(!doc.pending)continue;
 for(const s of doc.pending.proposal.weeks[f.w.index].sessions.filter(s=>s.sport==='RUN'))console.log('  proposal:',brief(s));
 const a=t.api.accept({actor:t.actor,decisionId:doc.pending.decisionId,expectedVersion:t.version()});console.log('  accept ok='+a.ok);
 const v=t.api.plan({actor:t.actor,week:f.w.index}).view;
 for(const s of v.week.sessions.filter(s=>s.sport==='RUN'))console.log('  planView:',s.id,s.date,s.role,'status='+s.status,'(no moved/movedTo/key in view)');
 for(const s of t.doc().program.weeks[f.w.index].sessions.filter(s=>s.sport==='RUN'&&(s.moved||s.movedTo)))console.log('  record:',brief(s));
}
