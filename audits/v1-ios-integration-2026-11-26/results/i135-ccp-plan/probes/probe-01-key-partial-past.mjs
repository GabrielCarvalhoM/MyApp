// Probe 1 (read-only): what the record and planView hold for key, partial, moved, past-without-report. Synthetic athlete A (8 weeks).
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,at,reportOf}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
const {loggedEntries}=await import(R+'ios/Packages/CoachingPresentation/Facade/app-projections.mjs');
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const t=athlete({newId,id:'probe-1',weeks:8});
const en=t.enroll();console.log('enroll',en.ok);
const p=t.doc().program;
const w0=p.weeks[0];
console.log('PROGRAM w0 sessions (record):');
for(const s of w0.sessions)console.log(' ',s.id,s.date,s.sport,s.role,'key='+s.key,'essential='+s.essential,'optional='+s.optional,'status='+s.status,s.moved?'moved='+JSON.stringify(s.moved):'',s.movedTo?'movedTo='+s.movedTo:'');
console.log('session keys in record:',Object.keys(w0.sessions[0]).sort().join(','));
const v=t.api.plan({actor:t.actor}).view;
console.log('PLANVIEW session keys:',Object.keys(v.week.sessions[0]).sort().join(','));
// FD-16: move the clock to Thursday of week 0 with no report.
t.set(w0.sessions.find(s=>s.prescription).date,'08:00');
const thu=new Date(Date.parse(w0.startDate+'T00:00:00Z')+3*864e5).toISOString().slice(0,10);t.set(thu,'12:00');
const v2=t.api.plan({actor:t.actor}).view;
console.log('FD-16 today='+v2.today);
for(const s of v2.week.sessions)console.log(' ',s.id,s.date,s.role,'status='+s.status,'executable='+s.executable,'prescription='+(s.prescription?'yes':'null'));
const o=t.it.read({actor:t.actor});console.log('logged entries:',loggedEntries(t.it.visible(o.doc)).length);
// FD-3: a partial run (completed, 60% of minutes) on the first past run session, then the record row.
const first=w0.sessions.find(s=>s.sport==='RUN'&&s.prescription&&s.date<v2.today);
const form=t.form(first,{actual:{minutes:Math.round(first.prescription.durationMinutes*0.6)}});
console.log('partial form actual:',JSON.stringify(form.actual));
const sub=t.submit({kind:'WEEKLY_REVIEW',eligibility:{status:'NONCLINICAL_CONFIRMED',assessedAt:v2.today,pain:false,persistentPain:false,injury:false,illness:false,functionalLimitation:false,clinicalConcern:false},observations:[{...form,observedAt:at(first.date,'07:40')}]});
console.log('submit',sub.ok,sub.error?.code??'',sub.status??'',sub.action??'');
const row=t.rows().find(r=>r.sessionId===first.id);
console.log('record row keys:',row?Object.keys(row).sort().join(','):'none');
console.log('record row partial field:',row&&'partial' in row?row.partial:'(absent)','context.sessionType=',row?.context?.sessionType);
const e=loggedEntries(t.rows()).find(x=>x.sessionId===first.id);console.log('loggedEntry:',JSON.stringify({completed:e?.completed,minutes:e?.minutes}));
const d=t.doc().decisions.at(-1);console.log('decision',d.kind,d.status,d.action,'reason:',String(d.reason).slice(0,300));
