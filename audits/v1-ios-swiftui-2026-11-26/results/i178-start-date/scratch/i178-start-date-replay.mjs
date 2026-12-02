// RepMile #178 engine replay (read-only; in-memory store; synthetic athlete = the Figma persona Lucas of OnboardingTests.lucasGolden; no
// personal data). The onboarding as the app sends it (`OnboardingDraft.build`) with the start the athlete picks on 11b, asOf = the day of the
// onboarding (the device's day): what the engine answers, where its week 1 starts, which days week 1 holds and whether any session is dated
// before the start (retroactive) or a scheduled day is dropped from the partial first week.
// Usage: node i178-start-date-replay.mjs <repo root>
import fs from 'node:fs';
const ROOT=process.argv[2];
const {athlete}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const {weekPlan}=await import(ROOT+'/ios/Packages/CoachingPresentation/Facade/app-projections.mjs');
const golden=JSON.parse(fs.readFileSync(ROOT+'/ios/Packages/RepMileUI/Tests/RepMileUIUnitTests/OnboardingTests.swift','utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const addDay=(d,n)=>new Date(Date.parse(d+'T12:00:00Z')+n*86400000).toISOString().slice(0,10);
const gap=(a,b)=>Math.round((Date.parse(b)-Date.parse(a))/86400000);
const wd=d=>['Sun','Mon','Tue','Wed','Thu','Fri','Sat'][new Date(d+'T12:00:00Z').getUTCDay()];
// The schedule's weekday convention (golden: runDays [1,3,5,6], strengthDays [0,2,3]; longRunDay 5).
const planLengths=[4,8,12,16];
let fails=0,runs=0;
function onboard({asOf,start,race,kind='10K',tz=-180,clockTime='12:00:00',schedule=golden.schedule}){
 const weeks=planLengths.find(w=>gap(start,race)<w*7);
 const ath={...golden.athlete,eligibility:{...golden.athlete.eligibility,assessedAt:asOf},goals:{...golden.athlete.goals,run:{kind:'RACE',event:{kind,date:race}}}};
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf,startDate:start,weeks,timezoneOffsetMinutes:tz,learningConsent:false,athlete:ath,schedule};
 const off=(tz<0?'-':'+')+String(Math.floor(Math.abs(tz)/60)).padStart(2,'0')+':'+String(Math.abs(tz)%60).padStart(2,'0');
 const t=athlete({newId,id:'i178-'+(++seq),weeks,start:`${asOf}T${clockTime}${off}`});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'i178-'+seq});
 return {o,t,weeks,intake};
}
function check(label,args,{expect='PROPOSED'}={}){
 runs++;const {o,t,weeks}=onboard(args);
 if(o.status!==expect){fails++;console.log(`FAIL ${label}: ${o.status} ${JSON.stringify(o.missingInputs??o.errors??o.reason??o.error).slice(0,160)}`);return;}
 if(expect!=='PROPOSED'){console.log(`ok   ${label}: ${o.status} ${JSON.stringify(o.errors??o.missingInputs??o.error??'').slice(0,120)}`);return;}
 const view=t.api.plan({actor:t.actor}).view,doc=t.doc(),wp=weekPlan(doc,{today:view.today});
 const w1=doc.program.weeks[0],w2=doc.program.weeks[1];
 const sess=w=>(w.sessions??[]).filter(s=>s.status!=='REST');
 const s1=sess(w1),s2=sess(w2);
 const before=doc.program.weeks.flatMap(w=>w.sessions??[]).filter(s=>s.date<args.start);
 const outside=s1.filter(s=>s.date<w1.startDate||s.date>addDay(w1.startDate,6));
 const days1=[...new Set(s1.map(s=>s.date))].sort().map(d=>wd(d)+' '+d.slice(5)+':'+s1.filter(s=>s.date===d).map(s=>s.sport[0]).join('')).join(' ');
 const days2=[...new Set(s2.map(s=>s.date))].sort().map(d=>wd(d)+':'+s2.filter(s=>s.date===d).map(s=>s.sport[0]).join('')).join(' ');
 const problems=[];
 if(doc.program.startDate!==args.start)problems.push(`program.startDate ${doc.program.startDate}≠${args.start}`);
 if(w1.startDate!==args.start)problems.push(`week1.startDate ${w1.startDate}≠${args.start}`);
 if(before.length)problems.push(`${before.length} session(s) before the start`);
 if(outside.length)problems.push(`${outside.length} week-1 session(s) outside its 7 days`);
 if(view.today!==args.asOf)problems.push(`view.today ${view.today}≠asOf ${args.asOf}`);
 // A full first week from any start: the engine's week is 7 days from the start, so it holds every scheduled weekday once (none dropped).
 const sched=new Set([...args.schedule?.runDays??golden.schedule.runDays,...args.schedule?.strengthDays??golden.schedule.strengthDays]);
 if(problems.length){fails++;console.log(`FAIL ${label}: ${problems.join('; ')}`);}
 console.log(`${problems.length?'    ':'ok  '} ${label}: weeks=${weeks} view.weeks=${view.weeks} weekIndex=${view.weekIndex} state=${view.state} today=${view.today} w1=${w1.startDate}(${wd(w1.startDate)}) w1 sessions=${s1.length} w2 sessions=${s2.length}`);
 console.log(`       w1: ${days1}`);console.log(`       w2: ${days2}`);
 return {view,doc,wp};
}
// asOf: Tuesday 2026-12-01 (the Founder's test day). Race: a 10 km on 2027-02-14 (fits 12 weeks from every start below).
const race='2027-02-14';
console.log('# start today / next Monday / mid-week (asOf Tue 2026-12-01)');
check('start today (Tue 12-01)',{asOf:'2026-12-01',start:'2026-12-01',race});
check('next Monday (12-07)',{asOf:'2026-12-01',start:'2026-12-07',race});
check('mid-week Thursday (12-03)',{asOf:'2026-12-01',start:'2026-12-03',race});
check('Saturday (12-05, long run day)',{asOf:'2026-12-01',start:'2026-12-05',race});
check('Sunday (12-06)',{asOf:'2026-12-01',start:'2026-12-06',race});
check('+28 days (12-29, Tue)',{asOf:'2026-12-01',start:'2026-12-29',race});
console.log('# month and year turn');
check('month turn: start Mon 11-30 asOf Fri 11-27 ... start 12-01',{asOf:'2026-11-27',start:'2026-12-01',race});
check('year turn: asOf 12-28, start Thu 12-31',{asOf:'2026-12-28',start:'2026-12-31',race});
check('year turn: asOf 12-30, start Fri 2027-01-01',{asOf:'2026-12-30',start:'2027-01-01',race});
check('year turn: asOf 12-31 start today',{asOf:'2026-12-31',start:'2026-12-31',race});
console.log('# timezone / date (the device day travels as asOf; the clock instant is local late night or early morning)');
check('UTC-3 23:30 local, start today',{asOf:'2026-12-01',start:'2026-12-01',race,clockTime:'23:30:00'});
check('UTC-3 00:15 local, start today',{asOf:'2026-12-01',start:'2026-12-01',race,clockTime:'00:15:00'});
check('UTC+9 00:15 local, start today',{asOf:'2026-12-01',start:'2026-12-01',race,tz:540,clockTime:'00:15:00'});
check('UTC-10 23:30 local, start today',{asOf:'2026-12-01',start:'2026-12-01',race,tz:-600,clockTime:'23:30:00'});
console.log('# day with two modalities (golden Wed: run day 3 and strength day 3) as the first day');
check('start on the double day',{asOf:'2026-12-01',start:'2026-12-02',race});
console.log('# limits the engine already applies (the app must keep them; never sent)');
check('start before asOf',{asOf:'2026-12-01',start:'2026-11-30',race},{expect:'INVALID_INPUT'});
check('10 km 6 days after the start',{asOf:'2026-12-01',start:'2026-12-01',race:'2026-12-07'},{expect:'INVALID_INPUT'});
check('10 km 7 days after a today start',{asOf:'2026-12-01',start:'2026-12-01',race:'2026-12-08'});
check('10 km at day 111 from a Thursday start (16 weeks)',{asOf:'2026-12-01',start:'2026-12-03',race:addDay('2026-12-03',111)});

// ---- Part 2: the app's translation (OnboardingDraft.engineSchedule): the engine dates a session `startDate + w*7 + day`
// (r6-program.mjs onDate), so `day` is an offset from the start, not a weekday. The athlete's weekdays (0 = Monday) are rotated to the start:
// offset = (weekday - startWeekday + 7) % 7. A Monday start is the identity (today's app, unchanged).
const mon0=d=>(new Date(d+'T12:00:00Z').getUTCDay()+6)%7;
const rot=(days,start)=>days.map(d=>(d-mon0(start)+7)%7).sort((a,b)=>a-b);
const rotated=(start,s=golden.schedule)=>({...s,runDays:rot(s.runDays,start),strengthDays:rot(s.strengthDays,start),longRunDay:rot([s.longRunDay],start)[0]});
const fam=x=>x.sport==='RUN'?(x.prescription?.family??x.role??'RUN'):(x.role??'STRENGTH');
const sig=x=>`${fam(x)}:${x.prescription?.durationMinutes??''}:${(x.prescription?.exercises??[]).map(e=>e.sets).join('')}`;
function weekdays(doc,k){const out={};for(const x of (doc.program.weeks[k].sessions??[]).filter(s=>s.status!=='REST'))(out[mon0(x.date)]??=[]).push(x.sport[0]);
 return Object.keys(out).sort().map(k=>['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][k]+':'+out[k].sort().join('')).join(' ');}
const want=(()=>{const o={};for(const d of golden.schedule.runDays)(o[d]??=[]).push('R');for(const d of golden.schedule.strengthDays)(o[d]??=[]).push('S');
 return Object.keys(o).sort().map(k=>['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][k]+':'+o[k].sort().join('')).join(' ');})();
console.log(`\n# Part 2: rotated schedule (the athlete's weekdays: ${want}; long run ${['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][golden.schedule.longRunDay]})`);
const mondayRef=onboard({asOf:'2026-12-01',start:'2026-12-07',race}).t.doc();
const refMulti=k=>(mondayRef.program.weeks[k].sessions??[]).filter(s=>s.status!=='REST').map(sig).sort().join('|');
const refLong=mondayRef.program.weeks[0].sessions.find(x=>x.role==='LONG'||x.prescription?.family==='LONG');
function checkRot(label,{asOf,start,race:r=race,tz=-180,clockTime}){
 runs++;const {o,t}=onboard({asOf,start,race:r,tz,clockTime,schedule:rotated(start)});
 if(o.status!=='PROPOSED'){fails++;console.log(`FAIL ${label}: ${o.status}`);return;}
 const doc=t.doc(),view=t.api.plan({actor:t.actor}).view,w1=doc.program.weeks[0],problems=[];
 const all=doc.program.weeks.flatMap(w=>w.sessions??[]).filter(s=>s.status!=='REST');
 if(w1.startDate!==start)problems.push('week1 start');
 if(all.some(s=>s.date<start))problems.push('session before the start');
 const got1=weekdays(doc,0),got2=weekdays(doc,1);
 const race1=all.filter(s=>s.role==='RACE').map(s=>s.date);
 const w1x=(w1.sessions??[]).filter(s=>s.status!=='REST'&&s.role!=='RACE').map(s=>s.sport[0]).sort().join('');
 if(got2!==want)problems.push(`week 2 weekdays ${got2}`);
 const exp1=(w1.sessions??[]).filter(s=>s.status!=='REST'&&s.role!=='RACE').length;
 if(exp1!==golden.schedule.runDays.length+golden.schedule.strengthDays.length)problems.push(`week 1 holds ${exp1} sessions (chosen ${golden.schedule.runDays.length+golden.schedule.strengthDays.length})`);
 const long1=w1.sessions.find(x=>x.role==='LONG'||x.prescription?.family==='LONG');
 if(long1&&mon0(long1.date)!==golden.schedule.longRunDay)problems.push(`long run on ${long1.date}`);
 const same=(w1.sessions??[]).filter(s=>s.status!=='REST').map(sig).sort().join('|')===refMulti(0);
 const byDay=w=>w.filter(s=>s.status!=='REST').map(x=>mon0(x.date)+' '+sig(x)).sort().join('|');
 const sameDay=byDay(w1.sessions??[])===byDay(mondayRef.program.weeks[0].sessions??[]);
 if(problems.length){fails++;console.log(`FAIL ${label}: ${problems.join('; ')}`);}
 console.log(`${problems.length?'    ':'ok  '} ${label}: weeks=${doc.program.weeks.length} state=${view.state} w1=${w1.startDate}(${wd(w1.startDate)}) sessions w1=${exp1}${race1.length?' race '+race1:''}; week-1 prescriptions ${same?'identical to':'differ from'} the Monday start${same?(sameDay?', on the same weekdays':', strength templates on other weekdays'):''}`);
 console.log(`       w1 weekdays: ${got1}`);console.log(`       w2 weekdays: ${got2}`);
 if(!same){const a=(w1.sessions??[]).filter(s=>s.status!=='REST').map(x=>wd(x.date)+' '+sig(x)).join(', ');console.log(`       w1: ${a}`);
  console.log(`       Monday ref w1: ${(mondayRef.program.weeks[0].sessions??[]).filter(s=>s.status!=='REST').map(x=>wd(x.date)+' '+sig(x)).join(', ')}`);}
}
for(const [label,a] of [['today Tue 12-01',{asOf:'2026-12-01',start:'2026-12-01'}],['next Monday 12-07 (identity)',{asOf:'2026-12-01',start:'2026-12-07'}],
 ['Thu 12-03',{asOf:'2026-12-01',start:'2026-12-03'}],['Wed 12-02 (double day first)',{asOf:'2026-12-01',start:'2026-12-02'}],['Sat 12-05 (long-run day first)',{asOf:'2026-12-01',start:'2026-12-05'}],
 ['Sun 12-06',{asOf:'2026-12-01',start:'2026-12-06'}],['+28 Tue 12-29',{asOf:'2026-12-01',start:'2026-12-29'}],
 ['year turn Thu 12-31 (asOf 12-28)',{asOf:'2026-12-28',start:'2026-12-31'}],['year turn Fri 2027-01-01 (asOf 12-30)',{asOf:'2026-12-30',start:'2027-01-01'}],
 ['month turn Tue 12-01 (asOf 11-27)',{asOf:'2026-11-27',start:'2026-12-01'}],
 ['UTC+9 00:15 today',{asOf:'2026-12-01',start:'2026-12-01',tz:540,clockTime:'00:15:00'}],['UTC-10 23:30 today',{asOf:'2026-12-01',start:'2026-12-01',tz:-600,clockTime:'23:30:00'}],
 ['10 km 7 days after a today start',{asOf:'2026-12-01',start:'2026-12-01',race:'2026-12-08'}]])checkRot(label,a);
console.log(fails?`FAILURES ${fails} of ${runs}`:`ALL PASS ${runs}`);process.exit(fails?1:0);
