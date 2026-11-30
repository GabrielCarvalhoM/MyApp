// Probe 9 (FD-3, FD-16): four rows of one week — short-but-completed, stopped with minutes, not done, no report — what the record keeps
// (row.partial), what the projection shows today, and how the engine's own week review reads each (program.decisions[].reasons).
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,ELIG,at,addDays}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
const {loggedEntries}=await import(R+'ios/Packages/CoachingPresentation/Facade/app-projections.mjs');
let seq=0;const t=athlete({newId:p=>`${p}_${String(++seq).padStart(6,'0')}`,id:'probe-9',weeks:8});t.enroll();
const p=t.doc().program,w=p.weeks[0],runs=w.sessions.filter(s=>s.sport==='RUN'&&s.prescription),str=w.sessions.filter(s=>s.sport==='STRENGTH');
const sun=addDays(w.startDate,6);t.set(sun,'20:00');
const f=(s,actual)=>{const x=t.form(s);return {...x,actual:{...x.actual,...actual},observedAt:at(s.date,'07:40')};};
const short=f(runs[0],{completed:true,minutes:Math.round(runs[0].prescription.durationMinutes*0.6)});
const stopped=f(runs[1],{completed:false,minutes:12,stop:{reason:'TIME'}});
const notDone={sessionId:runs[2].id,occurrenceDate:runs[2].date,observedAt:at(runs[2].date,'21:00'),actual:{completed:false},response:{}};
// runs[3] (LONG): no report. Strength: both done as prescribed.
const obs=[short,stopped,notDone,...str.map(s=>({...t.form(s),observedAt:at(s.date,'19:00')}))];
const r=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(sun),observations:obs});console.log('review ok',r.ok,r.error?.code??'');
const rows=t.rows();
for(const s of runs){const row=rows.find(x=>x.sessionId===s.id&&!x.fact);const e=loggedEntries(rows).find(x=>x.sessionId===s.id);
 console.log(s.id.padEnd(10),s.role.padEnd(5),'record:',row?`completed=${row.actual.completed} minutes=${row.actual.minutes??'-'} partial=${row.partial}`:'(no row)','| projection today:',e?`completed=${e.completed} minutes=${e.minutes} stopReason=${e.stopReason}`:'(no entry)');}
const d=t.doc().program.decisions.at(-1);
console.log('engine week review reasons (run):');for(const x of d.reasons.filter(x=>['EASY','LONG'].includes(x.key)))console.log('  ',x.key,x.gate,'|',x.why);
const v=t.api.plan({actor:t.actor,week:0}).view;console.log('planView today',v.today,'LONG',runs[3].date,'status',v.week.sessions.find(s=>s.id===runs[3].id).status,'executable',v.week.sessions.find(s=>s.id===runs[3].id).executable);
