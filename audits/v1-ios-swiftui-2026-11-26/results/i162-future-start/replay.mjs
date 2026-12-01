// #162 read-only replay against the REAL engine through the CoachingHost facade (front A, origin/claude/v1-ios-integration): does the engine ever
// keep a planned session reported BEFORE its date? Each case is a fresh synthetic athlete (athleteA, 8 weeks); the report is the WEEKLY_REVIEW
// observation the facade tests use (reportOf), observed on the day it is actually done ("today"), for a run and a strength session.
//   INT=<checkout of origin/claude/v1-ios-integration> node audits/v1-ios-swiftui-2026-11-26/results/i162-future-start/replay.mjs > result.json
import path from 'node:path';
const INT=process.env.INT;if(!INT){console.error('INT=<integration checkout> is required');process.exit(2);}
const {athleteA,ELIG,addDays,U,reportOf,at}=await import(path.join(INT,'CoachingCore/test/v1int-helpers.mjs'));
const {api:F}=await import(path.join(INT,'ios/Packages/CoachingHost/facade/entry.mjs'));
const docs=new Map();
globalThis.__chstore={load:id=>docs.get(id)??null,raw:id=>docs.get(id)??null,commit:(id,v,none,text)=>{const cur=docs.has(id)?JSON.parse(docs.get(id)).version:null;if(cur!==(none?null:v))return JSON.stringify({ok:false,conflict:true,version:cur});docs.set(id,text);return '{"ok":true}';},
 remove:id=>{docs.delete(id);},tombstone:()=>null,tombstoneOf:()=>null,setRaw:(id,t)=>{docs.set(id,t);}};
globalThis.__chTestMode=true;globalThis.__chIdSeq=0;
function athlete(id){
 const o=JSON.parse(F.open(JSON.stringify({athleteId:id,keyRef:'i162-synthetic-key',store:'native',anchor:'none',ids:'shared'})));if(!o.ok)throw new Error('open');
 const t={clock:Date.parse('2026-11-14T12:00:00-03:00')};let n=0;
 t.f=(fn,args)=>JSON.parse(args===undefined?F[fn](t.clock):F[fn](JSON.stringify(args),t.clock));
 t.version=()=>t.f('version').version;
 t.set=(d,h='12:00')=>{t.clock=Date.parse(at(d,h));};
 t.submit=review=>t.f('submit',{review,clientRequestId:`${id}-${++n}`,expectedVersion:t.version()});
 if(!t.f('onboard',{intake:athleteA({weeks:8,id}),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:true},clientRequestId:`${id}-0`}).ok)throw new Error('onboard');
 t.doc=()=>JSON.parse(docs.get(id));
 t.env=()=>({program:t.doc().program,presentation:{runSessions:t.f('presentation').inForce??{}}});
 return t;
}
const DEVICE_ONLY=['gpsQuality','measurement'],ATHLETE_ONLY=['conditions','walkBreaks','stop','rpe'];
const drop=(o,keys)=>Object.fromEntries(Object.entries(o).filter(([k])=>!keys.includes(k)));
const answer=a=>({ok:a.ok,code:a.error?.code??null,status:a.status??null,action:a.action??null,recorded:a.recorded?.length??0,
 kept:(a.recorded??[]).filter(x=>x.kept!==false).length,notKept:(a.recorded??[]).filter(x=>x.kept===false).map(x=>x.reason??x.code??'NOT_KEPT'),
 missingInputs:a.decision?.missingInputs??a.missingInputs??null});
/** `pick(sessions)` done on `todayOf(session)` the way the app does it: a run started in the app is delivered on the device channel
 * (importActivities, the recorder's voice) and then the athlete's report (submit, athlete voice only); a strength session is the athlete's report. */
function report(id,pick,todayOf){
 const t=athlete(id);
 const all=t.f('sessions').weeks.filter(Boolean).flatMap(w=>w.sessions);
 const s=pick(all);const today=todayOf(s,t.doc().program.startDate);t.set(today,'07:50');
 const r=reportOf(t.env(),s);
 const out={session:{id:s.id,sport:s.sport,date:s.date,executable:s.executable},today,planToday:t.f('plan',{}).view.today,daysEarly:(Date.parse(s.date)-Date.parse(today))/864e5};
 if(s.sport==='RUN'){
  const act={activityId:`APP-${s.id}`,activityType:'RUN',sessionId:s.id,observedAt:at(today,'07:45'),actual:drop(r.actual,ATHLETE_ONLY)};
  out.device=answer(t.f('importActivities',{activities:[act],clientRequestId:`${id}-dev`,expectedVersion:t.version()}));
 }
 // As the app sends it (RunReportViewModel.makeObservation / StrengthLogViewModel): occurrenceDate = the session's planned date, observedAt = now.
 const obs={sessionId:r.sessionId,occurrenceDate:s.date,observedAt:at(today,'07:48'),actual:s.sport==='RUN'?drop(r.actual,DEVICE_ONLY):r.actual,response:{...U}};
 out.harnessOccurrenceDate=r.occurrenceDate??null;
 out.athlete=answer(t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(today),observations:[obs]}));
 const v=t.f('plan',{}).view;
 out.viewAfter={state:v.state,pending:v.pending?.change??null,question:v.question?.missingInputs??null,lastDecision:v.lastDecision?.status?.raw??v.lastDecision?.status??null};
 out.keptInRecord=t.f('loggedEntries').entries.filter(e=>e.sessionId===s.id&&!e.superseded).map(e=>({date:e.date,completed:e.completed,minutes:e.minutes??null}));
 return out;
}

/** Two runs on one day, as in the live journey: today's planned run, then a run planned for a later day, both started in the app the same day. */
function twoRunsOneDay(id,hhmm){
 const t=athlete(id);
 const runs=t.f('sessions').weeks.filter(Boolean).flatMap(w=>w.sessions).filter(s=>s.sport==='RUN'&&s.executable);
 const a=runs[0],b=runs.find(s=>s.date>a.date);const today=a.date;
 const one=(s,end,tag)=>{t.set(today,end);const r=reportOf(t.env(),s);
  const dev=answer(t.f('importActivities',{activities:[{activityId:`APP-${s.id}`,activityType:'RUN',sessionId:s.id,observedAt:at(today,end),actual:drop(r.actual,ATHLETE_ONLY)}],clientRequestId:`${id}-${tag}-dev`,expectedVersion:t.version()}));
  const ath=answer(t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(today),observations:[{sessionId:s.id,occurrenceDate:s.date,observedAt:at(today,end),actual:drop(r.actual,DEVICE_ONLY),response:{...U}}]}));
  return {session:{id:s.id,date:s.date},end,device:dev,athlete:ath};};
 const first=one(a,'07:45','a'),second=one(b,hhmm,'b');
 const v=t.f('plan',{}).view;
 return {today,first,second,viewAfter:{state:v.state,pending:v.pending?.change??null,question:v.question?.missingInputs??null},
  entries:t.f('loggedEntries').entries.filter(e=>!e.superseded).map(e=>({sessionId:e.sessionId,date:e.date,completed:e.completed}))};
}
const cases={
 twoRunsSameDayEvening:twoRunsOneDay('i162-two-pm','18:30'),
 twoRunsSameDayBackToBack:twoRunsOneDay('i162-two-am','08:40'),
 runOnItsDay:report('i162-run-day',ss=>ss.find(s=>s.sport==='RUN'&&s.executable),s=>s.date),
 runOneDayEarly:report('i162-run-1',ss=>ss.find(s=>s.sport==='RUN'&&s.executable&&s.date>ss[0].date),s=>addDays(s.date,-1)),
 runNextWeekEarly:report('i162-run-w1',ss=>ss.find(s=>s.sport==='RUN'&&s.id.startsWith('w1-')),(s,st)=>st),
 strengthOnItsDay:report('i162-str-day',ss=>ss.find(s=>s.sport==='STRENGTH'&&s.executable),s=>s.date),
 strengthOneDayEarly:report('i162-str-1',ss=>ss.find(s=>s.sport==='STRENGTH'&&s.executable&&s.date>ss[0].date),s=>addDays(s.date,-1)),
 strengthNextWeekEarly:report('i162-str-w1',ss=>ss.find(s=>s.sport==='STRENGTH'&&s.id.startsWith('w1-')),(s,st)=>st)
};
console.log(JSON.stringify(cases,null,1));
