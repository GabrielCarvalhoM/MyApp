// RepMile #159 engine replay (read-only; in-memory store; synthetic athlete = the Figma persona Lucas of OnboardingTests.lucasGolden; no
// personal data). The onboarding as the app sends it (`OnboardingDraft.build`), start Monday and a 10 km race N days later, for each plan
// length the engine accepts: what the engine answers, how many weeks it plans, its phases and the week that holds the race.
// Usage: node i159-weeks-to-race.mjs <repo root>
import fs from 'node:fs';
const ROOT=process.argv[2];
const {athlete}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const {weekPlan}=await import(ROOT+'/ios/Packages/CoachingPresentation/Facade/app-projections.mjs');
const golden=JSON.parse(fs.readFileSync(ROOT+'/ios/Packages/RepMileUI/Tests/RepMileUIUnitTests/OnboardingTests.swift','utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const addDay=(d,n)=>new Date(Date.parse(d+'T12:00:00Z')+n*86400000).toISOString().slice(0,10);
let failures=0,proposed=0;
function onboard(start,race,weeks,kind='10K'){const asOf=addDay(start,-6);
 const ath={...golden.athlete,eligibility:{...golden.athlete.eligibility,assessedAt:asOf},goals:{...golden.athlete.goals,run:{kind:'RACE',event:{kind,date:race}}}};
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf,startDate:start,weeks,timezoneOffsetMinutes:-180,learningConsent:false,athlete:ath,schedule:golden.schedule};
 const t=athlete({newId,id:'i159-'+(++seq),weeks,start:asOf+'T12:00:00-03:00'});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'i159-'+seq});
 if(o.status!=='PROPOSED')return `${o.status} ${JSON.stringify(o.missingInputs??o.errors??o.reason??o.error)}`.slice(0,200);
 const v=t.api.plan({actor:t.actor}).view;const wp=weekPlan(t.doc(),{today:v.today});
 const raceWeek=wp.weeks.findIndex(w=>w.startDate<=race&&race<=addDay(w.startDate,6));proposed++;
 const gap=Math.round((Date.parse(race)-Date.parse(start))/86400000),swift=Math.floor(gap/7)+1,rw=wp.weeks.findIndex(w=>w.phase==='RACE_WEEK')+1;
 // OnboardingDraft.raceWeek (Swift, 04/08) and OnboardingPlanPreview.raceWeeks (31/33, the RACE_WEEK phase) against the engine.
 if(rw!==raceWeek+1||swift!==rw){failures++;console.log(`   FAIL raceWeek swift=${swift} RACE_WEEK=${rw} holds=${raceWeek+1}`);}
 return `PROPOSED weeks=${v.weeks} phases=${wp.weeks.map(w=>w.phase).join(',')} raceInWeek=${raceWeek+1} lastDay=${addDay(wp.startDate,v.weeks*7-1)}`;}
const start='2026-12-07';
for(const kind of ['10K','5K','HALF_MARATHON'])for(const gap of [7,13,14,21,27,28,29,35,55,56,57,83,84,85,111,112]){const race=addDay(start,gap);
 console.log(`${kind} gap ${gap} days (race ${race}, floor ${Math.floor(gap/7)} wk + ${gap%7} d):`);
 for(const w of [4,8,12,16])console.log(`   weeks=${w}: ${onboard(start,race,w,kind)}`);}
console.log(failures?`FAILURES ${failures}`:`ALL PASS: in all ${proposed} proposed plans the week holding the race is the RACE_WEEK phase and equals floor(gap/7)+1`);process.exit(failures?1:0);
