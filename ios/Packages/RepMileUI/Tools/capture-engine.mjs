// RepMile front C · engine captures the shared fixtures do not hold (#73): what the CURRENT CoachingCore answers when a warning sign carries the
// URGENT_CARE_ADVISED guidance level. Nothing here is written by hand and no rule is restated: each file is a real answer of the frozen engine
// for a synthetic athlete, through the integration boundary as front A's host calls it (`integration.submit`, then the plan view the host
// facade appends, `done` of api.mjs), or a real plan view. Fixture mode (FixtureCoachingWriter) replays them; the app bundles the output folder
// as the `Captures` folder reference. CoachingCore, CoachingPresentation and their fixtures are read only (frozen).
//
// Run: node ios/Packages/RepMileUI/Tools/capture-engine.mjs [outDir]   (default: ios/Packages/RepMileUI/Captures)
// Deterministic (ids from a counter, a fixed clock and key): two runs give the same bytes (evidence i73: `diff -r`).
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {athlete,ELIG,athleteA,CONSENTS} from '../../../../CoachingCore/test/v1int-helpers.mjs';
import {URGENT_SIGNS} from '../../../../CoachingCore/src/v1-f08.mjs';
import {warningSignSet,weekPlan,loggedEntries,PROJECTIONS_VERSION} from '../../CoachingPresentation/Facade/app-projections.mjs';

const HERE=path.dirname(fileURLToPath(import.meta.url));
const OUT=path.resolve(process.argv[2]??path.join(HERE,'../Captures'));fs.mkdirSync(OUT,{recursive:true});
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const addDay=(d,n=1)=>new Date(Date.parse(d+'T12:00:00Z')+n*86400000).toISOString().slice(0,10);
const index=[];
const level=x=>x?.decision?.guidance?.level??x?.view?.hold?.guidance?.level??x?.view?.lastDecision?.guidance?.level??null;
const save=(name,x,what)=>{fs.writeFileSync(path.join(OUT,name+'.json'),JSON.stringify(x,null,1)+'\n');
 index.push({file:name+'.json',what,status:x?.status??null,state:x?.view?.state??null,guidance:level(x)});return x;};
/** The answer as the host facade returns it: integration.submit, then the plan view after the write (api.mjs `done`, unchanged in shape). */
const hostAnswer=(t,r)=>{if(!r.ok)return r;const v=t.api.plan({actor:t.actor});return {...r,...(v.ok?{view:v.view}:{viewError:v.error,state:v.state})};};
const allNo=signs=>Object.fromEntries(signs.map(k=>[k,false]));
const fresh=name=>{const t=athlete({newId,id:'c73-'+name,weeks:12});const e=t.enroll();if(!e.ok)throw new Error('enroll '+e.error?.code);
 return {t,run:t.sessions(0).find(x=>x.sport==='RUN')};};
/** A clinical hold on record (PROFESSIONAL_ASSESSMENT): a run report with the screen flag "pain" answered yes. */
function held(name){const {t,run}=fresh(name);t.set(run.date,'20:00');
 const end=new Date(t.clock-15*60000).toISOString();
 const h=t.submit({kind:'WEEKLY_REVIEW',eligibility:{...ELIG(run.date),status:undefined,pain:true},
  observations:[{sessionId:run.id,occurrenceDate:run.date,observedAt:end,actual:{completed:true,minutes:40,rpe:4},
   response:{performance:'UNKNOWN',recovery:'UNKNOWN',effort:'ON_TARGET',nextDayFunction:'UNKNOWN'}}]});
 if(h.status!=='CLINICAL_HUMAN_REQUIRED')throw new Error('hold '+h.status);const day=addDay(run.date,3);t.set(day,'09:00');return {t,day};}
// NotFeeling100ViewModel.makeRequest: the condition, the engine's set answered, an intent, the screen answered and dated the plan's day.
const nf=(c,signs,intent,eligibility)=>({kind:'NOT_FEELING_100',wellbeing:{condition:c,warningSigns:signs,...(intent?{intent}:{})},eligibility});
// ReadinessViewModel.request: recovered, the READINESS set answered, both sports ready, no restriction, the screen.
const rd=(signs,eligibility)=>({kind:'READINESS_DECLARATION',readiness:{declaredRecovered:true,warningSigns:signs,
 sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}},eligibility});

const ill=warningSignSet('MILD_ILLNESS'),ready=warningSignSet('READINESS');
// 1. "Não estou 100%" with one urgent sign "sim", the others "não", and a screen none applies: one capture per urgent sign the app asks.
for(const k of URGENT_SIGNS.filter(k=>ill.warningSigns.includes(k))){const {t,run}=fresh('nf-'+k);t.set(run.date,'08:00');
 const a=save('nf-urgent-'+k,hostAnswer(t,t.submit(nf('MILD_ILLNESS',{...allNo(ill.warningSigns),[k]:true},ill.intents.at(-1),ELIG(run.date)))),
  `not 100% (MILD_ILLNESS), ${k} yes, screen none applies: CLINICAL_HUMAN_REQUIRED, URGENT_CARE_ADVISED, plan BLOCKED`);
 if(k===URGENT_SIGNS[0])save('plan-blocked-urgent',t.api.plan({actor:t.actor}),'plan view after an urgent sign: BLOCKED, hold.guidance URGENT_CARE_ADVISED');
 if(level(a)!=='URGENT_CARE_ADVISED')throw new Error('nf '+k+' '+level(a));}
// 2. The readiness declaration during a hold, with one urgent sign "sim" and the screen: one capture per urgent sign.
for(const k of URGENT_SIGNS.filter(k=>ready.warningSigns.includes(k))){const {t,day}=held('rd-'+k);
 const a=save('readiness-urgent-'+k,hostAnswer(t,t.submit(rd({...allNo(ready.warningSigns),[k]:true},ELIG(day)))),
  `readiness during a hold, ${k} yes, screen none applies: CLINICAL_HUMAN_REQUIRED, URGENT_CARE_ADVISED, the hold stands`);
 if(level(a)!=='URGENT_CARE_ADVISED')throw new Error('readiness '+k+' '+level(a));}
// 3. The readiness declaration with a sign that is not urgent: the hold stands at the professional-assessment level (never "de volta").
{const k='gettingWorse';const {t,day}=held('rd-'+k);
 const a=save('readiness-sign-'+k,hostAnswer(t,t.submit(rd({...allNo(ready.warningSigns),[k]:true},ELIG(day)))),
  `readiness during a hold, ${k} yes, screen none applies: CLINICAL_HUMAN_REQUIRED, PROFESSIONAL_ASSESSMENT, the hold stands`);
 if(level(a)!=='PROFESSIONAL_ASSESSMENT')throw new Error('readiness '+k+' '+level(a));}

// 4. #101: onboarding with a clinical sign marked on 27 Cuidados (persistentPain yes, the other flags unanswered, as the checklist sends them):
// the answer the host facade returns for `onboard` (api.mjs), no record written.
{const t=athlete({newId,id:'c101-onboard-clinical',weeks:12});const intake=athleteA({weeks:12,id:'c101-onboard-clinical'});
 intake.athlete.eligibility={assessedAt:intake.asOf,persistentPain:true};
 const a=save('onboard-clinical',t.api.onboard({actor:t.actor,intake,consents:CONSENTS,clientRequestId:'c101-1'}),
  'onboarding with a clinical sign marked (27 Cuidados): CLINICAL_HUMAN_REQUIRED, not enrolled');
 if(a.status!=='CLINICAL_HUMAN_REQUIRED'||a.enrolled!==false)throw new Error('onboard clinical '+a.status+' '+a.enrolled);}

// 5. #101: Lucas, the Figma's onboarding persona (`837:1144`), as the app sends him (the Swift golden request of OnboardingTests.lucasGolden,
// built by results/i101-onboarding/scratch/i101-engine-replay.mjs) on Saturday 24 Oct 2026: the record the app reads after "Montar meu plano"
// (fixture scenario `lucas-onboarded`, screens 31–34).
{const golden=JSON.parse(fs.readFileSync(path.join(HERE,'../Tests/RepMileUIUnitTests/OnboardingTests.swift'),'utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:'2026-10-24',startDate:golden.startDate,weeks:golden.weeks,timezoneOffsetMinutes:-180,
  learningConsent:false,athlete:golden.athlete,schedule:golden.schedule};
 const t=athlete({newId,id:golden.athlete.id,weeks:golden.weeks,start:'2026-10-24T12:00:00-03:00'});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c101-lucas-1'});
 if(o.status!=='PROPOSED')throw new Error('lucas '+o.status);
 save('lucas-plan',t.api.plan({actor:t.actor}),'#101 Lucas after onboarding: plan view, week 0 (8 weeks to the 10 km of 20 Dec)');
 save('lucas-sessions',t.api.sessions({actor:t.actor}),'#101 Lucas after onboarding: every week');
 save('lucas-presentation',t.it.presentation({actor:t.actor}),'#101 Lucas after onboarding: calibration by the 5 km in 21:48');
 save('lucas-week-plan',{ok:true,projections:PROJECTIONS_VERSION,...weekPlan(t.doc(),{today:t.api.plan({actor:t.actor}).view.today})},'#101 Lucas: projection weekPlan');
 const r=t.it.read({actor:t.actor});
 save('lucas-logged',{ok:true,projections:PROJECTIONS_VERSION,entries:loggedEntries(t.it.visible(r.doc))},'#101 Lucas: nothing logged yet');}

// 6. #101 SSCTR N1: the same Lucas with 10 strength minutes (screen 11 allows it). The engine enrols him, but every strength slot is
// REST_BY_DESIGN ("The chosen time cannot hold a supported strength session"): 31 and 34 must count and draw no strength (scenario `lucas10-onboarded`).
{const golden=JSON.parse(fs.readFileSync(path.join(HERE,'../Tests/RepMileUIUnitTests/OnboardingTests.swift'),'utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:'2026-10-24',startDate:golden.startDate,weeks:golden.weeks,timezoneOffsetMinutes:-180,
  learningConsent:false,athlete:golden.athlete,schedule:{...golden.schedule,strengthMinutes:10}};
 const t=athlete({newId,id:golden.athlete.id,weeks:golden.weeks,start:'2026-10-24T12:00:00-03:00'});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c101-lucas10-1'});
 if(o.status!=='PROPOSED')throw new Error('lucas10 '+o.status);
 const s0=t.doc().program.weeks[0].sessions.filter(x=>x.sport==='STRENGTH');
 if(!s0.length||s0.some(x=>x.role!=='REST_BY_DESIGN'||x.prescription!==null))throw new Error('lucas10: a strength session was prescribed');
 save('lucas10-plan',t.api.plan({actor:t.actor}),'#101 SSCTR N1: Lucas with 10 strength minutes, plan view week 0 (every strength slot REST_BY_DESIGN)');
 save('lucas10-sessions',t.api.sessions({actor:t.actor}),'#101 SSCTR N1: Lucas with 10 strength minutes, every week');
 save('lucas10-presentation',t.it.presentation({actor:t.actor}),'#101 SSCTR N1: Lucas with 10 strength minutes, presentation');
 save('lucas10-week-plan',{ok:true,projections:PROJECTIONS_VERSION,...weekPlan(t.doc(),{today:t.api.plan({actor:t.actor}).view.today})},'#101 SSCTR N1: projection weekPlan');
 const r=t.it.read({actor:t.actor});
 save('lucas10-logged',{ok:true,projections:PROJECTIONS_VERSION,entries:loggedEntries(t.it.visible(r.doc))},'#101 SSCTR N1: nothing logged yet');}

// 7. #160: "Não estou 100%" on the day of onboarding, before week 1 starts (the enrolment clock, before week 0's startDate), as the live app
// sends it: the engine answers HOLD (ok, "Review contract or chronology failed validation", nothing recorded, the view NEEDS_INPUT), with
// every sign "não" and, the same, with chest pain "sim" (no clinical route before week 1: reported for #160, engine frozen).
for(const [name,yes] of [['nf-hold-before-week1',null],['nf-hold-before-week1-chest','chestPainPressureOrTightness']]){
 const s=warningSignSet('MINOR_DISCOMFORT');const t=athlete({newId,id:'c160-'+name,weeks:12});if(!t.enroll().ok)throw new Error('enroll '+name);
 const day=new Date(t.clock-180*60000).toISOString().slice(0,10);
 if(day>=t.doc().program.weeks[0].startDate)throw new Error(name+': not before week 1');
 const a=save(name,hostAnswer(t,t.submit(nf('MINOR_DISCOMFORT',{...allNo(s.warningSigns),...(yes?{[yes]:true}:{})},s.intents.at(-1),ELIG(day)))),
  `#160 not 100% (MINOR_DISCOMFORT) before week 1, ${yes?yes+' yes':'every sign no'}, screen none applies: HOLD, view NEEDS_INPUT`);
 if(!a.ok||a.status!=='HOLD'||a.view?.state!=='NEEDS_INPUT')throw new Error(name+' '+a.status+' '+a.view?.state);}

// 8. #159: Lucas with a 10 km 29 days after the start (Monday 7 Dec 2026, race Tuesday 5 Jan 2027): the shortest length the engine accepts
// is 8 weeks; the engine puts the race in week 5 (RACE_WEEK) and plans POST_EVENT/NEXT_BLOCK after it (scenario of sync C 4).
{const golden=JSON.parse(fs.readFileSync(path.join(HERE,'../Tests/RepMileUIUnitTests/OnboardingTests.swift'),'utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
 const asOf='2026-12-01',athleteIntake={...golden.athlete,eligibility:{...golden.athlete.eligibility,assessedAt:asOf},
  goals:{...golden.athlete.goals,run:{kind:'RACE',event:{kind:'10K',date:'2027-01-05'}}}};
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf,startDate:'2026-12-07',weeks:8,timezoneOffsetMinutes:-180,
  learningConsent:false,athlete:athleteIntake,schedule:golden.schedule};
 const t=athlete({newId,id:golden.athlete.id,weeks:8,start:asOf+'T12:00:00-03:00'});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c159-race29-1'});
 if(o.status!=='PROPOSED')throw new Error('race29 '+o.status);
 save('race29-plan',t.api.plan({actor:t.actor}),'#159 Lucas, 10 km 29 days after the start: plan view week 0 (8 weeks, the engine horizon)');
 const wp=save('race29-week-plan',{ok:true,projections:PROJECTIONS_VERSION,...weekPlan(t.doc(),{today:t.api.plan({actor:t.actor}).view.today})},
  '#159 Lucas, 10 km 29 days after the start: projection weekPlan (RACE_WEEK is week 5)');
 if(wp.weeks.findIndex(w=>w.phase==='RACE_WEEK')!==4)throw new Error('race29: RACE_WEEK not week 5');
 save('race29-sessions',t.api.sessions({actor:t.actor}),'#159 Lucas, 10 km 29 days after the start: every week');
 save('race29-presentation',t.it.presentation({actor:t.actor}),'#159 Lucas, 10 km 29 days after the start: presentation');
 const r=t.it.read({actor:t.actor});
 save('race29-logged',{ok:true,projections:PROJECTIONS_VERSION,entries:loggedEntries(t.it.visible(r.doc))},'#159: nothing logged yet');}

// 9. #178: Lucas starting on the day the athlete picks on 11b, the schedule sent as the app sends it (`OnboardingDraft.engineDay`: the athlete's
// weekdays counted from the start, since the engine dates a session startDate + week×7 + day). "Hoje" on Tuesday 1 Dec 2026 (plan in force
// from today) and a Thursday 3 Dec start picked on the same Tuesday (before week 1). Replay: results/i178-start-date/scratch.
{const golden=JSON.parse(fs.readFileSync(path.join(HERE,'../Tests/RepMileUIUnitTests/OnboardingTests.swift'),'utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
 const mon0=d=>(new Date(d+'T12:00:00Z').getUTCDay()+6)%7,rot=(xs,s)=>xs.map(x=>(x-mon0(s)+7)%7).sort((a,b)=>a-b);
 for(const [name,start] of [['i178-today','2026-12-01'],['i178-thu','2026-12-03']]){
  const asOf='2026-12-01',sch=golden.schedule,athleteIntake={...golden.athlete,eligibility:{...golden.athlete.eligibility,assessedAt:asOf},
   goals:{...golden.athlete.goals,run:{kind:'RACE',event:{kind:'10K',date:'2027-02-14'}}}};
  const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf,startDate:start,weeks:12,timezoneOffsetMinutes:-180,learningConsent:false,
   athlete:athleteIntake,schedule:{...sch,runDays:rot(sch.runDays,start),strengthDays:rot(sch.strengthDays,start),longRunDay:rot([sch.longRunDay],start)[0]}};
  const t=athlete({newId,id:golden.athlete.id,weeks:12,start:asOf+'T12:00:00-03:00'});
  const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c178-'+name});
  if(o.status!=='PROPOSED')throw new Error(name+' '+o.status);
  const plan=save(name+'-plan',t.api.plan({actor:t.actor}),`#178 Lucas, plan starting ${start} (picked on Tuesday 1 Dec), schedule counted from the start: plan view week 0`);
  if(plan.view.week.startDate!==start)throw new Error(name+': week 1 does not start on the chosen day');
  const wrong=plan.view.week.sessions.filter(x=>x.status!=='REST'&&![...sch.runDays,...sch.strengthDays].includes(mon0(x.date)));
  if(wrong.length)throw new Error(name+': a session off the athlete\'s weekdays');
  save(name+'-week-plan',{ok:true,projections:PROJECTIONS_VERSION,...weekPlan(t.doc(),{today:plan.view.today})},`#178 Lucas, plan starting ${start}: projection weekPlan`);
  save(name+'-sessions',t.api.sessions({actor:t.actor}),`#178 Lucas, plan starting ${start}: every week`);
  save(name+'-presentation',t.it.presentation({actor:t.actor}),`#178 Lucas, plan starting ${start}: presentation`);
  const r=t.it.read({actor:t.actor});
  save(name+'-logged',{ok:true,projections:PROJECTIONS_VERSION,entries:loggedEntries(t.it.visible(r.doc))},'#178: nothing logged yet');}}

// 10. #147 B (Day-Based Training): Lucas as the app sends him after #147 B (the golden: no shift, "" turns), on Thursday 29 Oct 2026, his
// double day (run and strength): nothing done yet (scenario `double-day`), then the strength reported done at 07:00 (`double-day-strength-done`).
// The engine plans by day; the app shows neither a shift nor an order (`572:203`, `508:69`).
{const golden=JSON.parse(fs.readFileSync(path.join(HERE,'../Tests/RepMileUIUnitTests/OnboardingTests.swift'),'utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
 if(golden.schedule.runTurn!==''||golden.schedule.strengthTurn!=='')throw new Error('i147: the golden still sends a shift');
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:'2026-10-24',startDate:golden.startDate,weeks:golden.weeks,timezoneOffsetMinutes:-180,
  learningConsent:false,athlete:golden.athlete,schedule:golden.schedule};
 const t=athlete({newId,id:golden.athlete.id,weeks:golden.weeks,start:'2026-10-24T12:00:00-03:00'});
 const o=save('double-day-onboard',t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c147-double-1'}),
  '#147 B the onboard answer for Lucas with "" turns: PROPOSED, no question (QRE #188 P3-1)');
 if(o.status!=='PROPOSED')throw new Error('i147 '+o.status);
 const day='2026-10-29',both=t.doc().program.weeks[0].sessions.filter(x=>x.date===day);
 if(both.length!==2||!both.some(x=>x.sport==='RUN')||!both.some(x=>x.sport==='STRENGTH'))throw new Error('i147: 29 Oct is not a double day');
 if(t.doc().program.weeks.some(w=>w.sessions.some(x=>x.turn)))throw new Error('i147: a session carries a shift');
 const all=(name,what)=>{const v=t.api.plan({actor:t.actor});save(name+'-plan',v,what+': plan view');save(name+'-sessions',t.api.sessions({actor:t.actor}),what+': every week');
  save(name+'-presentation',t.it.presentation({actor:t.actor}),what+': presentation');
  save(name+'-week-plan',{ok:true,projections:PROJECTIONS_VERSION,...weekPlan(t.doc(),{today:v.view.today})},what+': projection weekPlan');
  save(name+'-logged',{ok:true,projections:PROJECTIONS_VERSION,entries:loggedEntries(t.it.visible(t.it.read({actor:t.actor}).doc))},what+': logged entries');};
 t.set(day,'06:30');all('double-day','#147 B Lucas on his double day (Thu 29 Oct), nothing done');
 const str=t.sessions(0).find(x=>x.date===day&&x.sport==='STRENGTH');t.set(day,'07:00');
 const r=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(day),observations:[t.form(str)]});if(!r.ok)throw new Error('i147 strength report '+(r.error?.code??r.status));
 all('double-day-strength-done','#147 B Lucas on his double day, the strength reported done at 07:00');}

// 11. #208 (QRE #213 P2): Lucas with no running goal (strength only), plan starting Tuesday 1 Dec: the engine programs no run, so its run
// calibration is NOT_APPLICABLE (RUNNING_NOT_PROGRAMMED) and Progresso's run cards must name no milestone (scenario `i208-strength-only`).
{const golden=JSON.parse(fs.readFileSync(path.join(HERE,'../Tests/RepMileUIUnitTests/OnboardingTests.swift'),'utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
 const asOf='2026-12-01',start='2026-12-01',sch=golden.schedule;
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf,startDate:start,weeks:12,timezoneOffsetMinutes:-180,learningConsent:false,
  athlete:{...golden.athlete,eligibility:{...golden.athlete.eligibility,assessedAt:asOf},goals:{strength:golden.athlete.goals.strength}},
  schedule:{strengthDays:sch.strengthDays,strengthMinutes:sch.strengthMinutes,strengthTurn:sch.strengthTurn}};
 const t=athlete({newId,id:golden.athlete.id,weeks:12,start:asOf+'T12:00:00-03:00'});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c208-strength-only'});
 if(o.status!=='PROPOSED')throw new Error('i208 strength only '+o.status);
 if(t.doc().program.weeks.some(w=>w.sessions.some(x=>x.sport==='RUN'&&x.status!=='REST')))throw new Error('i208: a run was programmed');
 const v=t.api.plan({actor:t.actor});save('i208-strength-only-plan',v,'#208 strength only (no running goal), plan starting today: plan view week 0');
 save('i208-strength-only-sessions',t.api.sessions({actor:t.actor}),'#208 strength only: every week');
 const pr=save('i208-strength-only-presentation',t.it.presentation({actor:t.actor}),'#208 strength only: presentation (run calibration NOT_APPLICABLE)');
 if(pr.readings?.runCalibration?.status!=='NOT_APPLICABLE')throw new Error('i208: run calibration '+pr.readings?.runCalibration?.status);
 save('i208-strength-only-week-plan',{ok:true,projections:PROJECTIONS_VERSION,...weekPlan(t.doc(),{today:v.view.today})},'#208 strength only: projection weekPlan');
 save('i208-strength-only-logged',{ok:true,projections:PROJECTIONS_VERSION,entries:loggedEntries(t.it.visible(t.it.read({actor:t.actor}).doc))},'#208 strength only: nothing logged yet');}

fs.writeFileSync(path.join(OUT,'INDEX.json'),JSON.stringify({generator:'ios/Packages/RepMileUI/Tools/capture-engine.mjs',files:index},null,1)+'\n');
console.log(`${index.length} captures → ${path.relative(process.cwd(),OUT)||'.'}`);
