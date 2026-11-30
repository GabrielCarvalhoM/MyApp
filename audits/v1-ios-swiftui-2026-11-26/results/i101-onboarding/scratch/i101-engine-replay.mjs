// RepMile #101 engine replay (read-only CoachingCore, in-memory store, synthetic athletes). Usage: node i101-engine-replay.mjs <repo root>
// 0. A JS replica of OnboardingDraft.build (Swift, front C) reproduces the Swift golden request of OnboardingTests.lucasGolden byte for byte.
// 1. The Figma personas the onboarding can send today (Lucas 10 km; the marathon with every criterion; the marathon without the base) are
//    accepted by the real engine through the real boundary (api.onboard), with the outcome the screens map.
// 2. The personas held by an open decision (Rafa and Marina: no plan length without a race, D03) are replayed ONLY to show what the held field
//    changes: with `weeks` given as the engine's own default (12, an assumption marked here, never sent by the app) they are accepted.
// 3. The safety and scope outcomes the onboarding maps (clinical sign, age outside 18–80, race under 7 days) and the D02 encodings.
// 7. Founder #120 item 10 B: a "Teste" result is not sent (no anchor, never MANUAL); the request is accepted and nothing is calibrated.
// 9. SSCTR N1: 10 strength minutes enrol with no strength prescribed (every slot REST_BY_DESIGN); 31/34 count only prescribed sessions.
// 8. Founder #120 copy against the engine: 23 "prova ou pista" calibrates, 24 Teste does not, 25 the first strength session of a never-trained
//    athlete is a short bodyweight practice (every strength-days × equipment case).
// 6. #126 (Founder, 2026-11-30): the four 06 strength-aim lines against the engine, every prescribed week, across full gym 1/2/3 days, dumbbells,
//    bodyweight only, a beginner (gym and bodyweight) and strength only.
// 4. Copy checks the screens rely on: the week-1 strength of a never-trained athlete (25 Marina note), the full-gym preset.
import fs from 'node:fs';
const ROOT=process.argv[2];
const {athlete}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
let failures=0;const check=(label,cond,extra='')=>{console.log(`  ${cond?'PASS':'FAIL'} ${label}${extra?' · '+extra:''}`);if(!cond)failures++;};
const sorted=v=>Array.isArray(v)?v.map(sorted):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,sorted(v[k])])):v;
const days=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/86400000);
const planWeeks=(start,race)=>{const g=days(start,race);return g<0?null:[4,8,12,16].find(w=>g<w*7)??null;};
const FULL_GYM=['BARBELL','RACK','BENCH','DUMBBELLS','MACHINES'];

// ---- The Swift builder, line for line (OnboardingDraft+Answers.build, OnboardingChoices). ----
const MONTHS={never:0,underSixMonths:1,sixMonthsToTwoYears:6,overTwoYears:24},TURN={morning:'AM',afternoon:'PM',night:'PM'};
function build(d,{athleteId,today,start,weeksOverride=null}){
 const runs=d.train!=='strengthOnly',lifts=d.train!=='runOnly';
 const eligibility=d.careNone?{status:'NONCLINICAL_CONFIRMED',pain:false,persistentPain:false,injury:false,illness:false,functionalLimitation:false,clinicalConcern:false}
  :Object.fromEntries(['pain','persistentPain','injury','illness','functionalLimitation','clinicalConcern'].filter(k=>d.care.includes(k)).map(k=>[k,true]));
 const startRunning=d.runAim?.noRace==='startRunning';
 const runMonths=startRunning?(['never','stopped'].includes(d.runStart)?0:MONTHS[d.runBand]):MONTHS[d.runBand];
 const sd=d.strengthBand==='never'?0:d.recentStrengthDays;
 let recent;if(startRunning&&d.runStart==='never')recent={longestRunMinutes:0,runDaysPerWeek:0,runMinutesPerWeek:0,strengthDaysPerWeek:sd};
 else if(startRunning&&d.runStart==='stopped')recent=d.recentRunDaysChoice===0?{longestRunMinutes:0,runDaysPerWeek:0,runMinutesPerWeek:0,strengthDaysPerWeek:sd}:null;
 else recent={longestRunMinutes:d.longestRunMinutes,runDaysPerWeek:d.recentRunDays,runMinutesPerWeek:d.recentRunMinutes,strengthDaysPerWeek:sd};
 const KIND={officialRace:'RACE_RESULT',track:'TIME_TRIAL'},MEAS={officialRace:'OFFICIAL',track:'TRACK'};
 const anchors=d.hasResult&&d.resultMeasure!=='test'?[{date:d.resultDay,distance:d.resultDistance,kind:KIND[d.resultMeasure],measurement:MEAS[d.resultMeasure],rpe:d.resultEffort,seconds:(['HALF_MARATHON','MARATHON'].includes(d.resultDistance)?d.resultHours*3600:0)+d.resultMinutes*60+d.resultSeconds,tolerated:d.resultTolerated}]:[];
 const race=d.runAim?.race;
 const run=race?{event:{date:d.raceDay,kind:race},kind:'RACE'}:{kind:{startRunning:'GENERAL',regularity:'REGULAR',performance:'PERFORMANCE'}[d.runAim?.noRace]};
 const weeks=race?planWeeks(start,d.raceDay):weeksOverride;
 const equipment=d.strengthPlace==='fullGym'?FULL_GYM:d.strengthPlace==='bodyweightOnly'?['BODYWEIGHT']:[...d.gymItems].sort();
 return {athlete:{ageYears:d.age,eligibility:{...eligibility,assessedAt:today},equipment,exerciseRotationPreference:'COACH_DECIDES',goals:{run,strength:d.strengthAim},id:athleteId,
  performanceAnchors:anchors,recent,runTrainingMonths:runMonths,specialPopulation:d.specialPopulation??[],strengthTrainingMonths:MONTHS[d.strengthBand]},
  schedule:{longRunDay:d.longRunDay,longRunMinutes:d.longRunMinutes,runDays:[...d.runDays].sort(),runMinutes:d.runMinutes,runTurn:TURN[d.runTurn],
   strengthDays:[...d.strengthDays].sort(),strengthMinutes:d.strengthMinutes,strengthTurn:TURN[d.strengthTurn]},startDate:start,weeks};
}
// IntakeRequest.encode (CoachingPresentation): the host's fields around the answers.
const intake=(a,asOf,learning)=>({version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf,startDate:a.startDate,weeks:a.weeks,timezoneOffsetMinutes:-180,learningConsent:learning,athlete:a.athlete,schedule:a.schedule});

// ---- The personas (OnboardingTests.lucas / marathon / marathonPrep; OnboardingDebugSeed rafa / marina). ----
const lucas={train:'both',runAim:{race:'10K'},raceDay:'2026-12-20',strengthAim:'STRENGTH',runDays:[1,3,5,6],strengthDays:[0,2,3],runTurn:'night',strengthTurn:'morning',longRunDay:5,
 runMinutes:60,longRunMinutes:100,strengthMinutes:55,strengthPlace:'fullGym',gymItems:[],age:32,recentRunDays:4,recentRunMinutes:200,longestRunMinutes:80,runBand:'overTwoYears',
 hasResult:true,resultDistance:'5K',resultMinutes:21,resultSeconds:48,resultDay:'2026-10-18',resultMeasure:'officialRace',resultEffort:9,resultTolerated:true,
 strengthBand:'overTwoYears',recentStrengthDays:3,care:[],careNone:true};
const marathon={...lucas,runAim:{race:'MARATHON'},raceDay:'2027-02-28',runDays:[0,1,3,4,6],strengthDays:[2],longRunDay:6,runMinutes:70,longRunMinutes:210,
 recentRunDays:5,recentRunMinutes:360,longestRunMinutes:150,hasResult:false};
const marathonPrep={...marathon,runDays:[1,3,6],strengthDays:[0,2],runMinutes:50,longRunMinutes:120,recentRunDays:3,recentRunMinutes:120,longestRunMinutes:50,runBand:'sixMonthsToTwoYears'};
const rafa={...lucas,runAim:{noRace:'performance'},raceDay:null,runDays:[1,3,6],strengthDays:[0],longRunDay:6,hasResult:false};
const marina={...lucas,runAim:{noRace:'startRunning'},raceDay:null,runStart:'never',runDays:[1,3,5],strengthDays:[2],longRunDay:5,runMinutes:20,longRunMinutes:20,strengthMinutes:15,
 strengthPlace:'bodyweightOnly',recentRunDays:null,recentRunMinutes:null,longestRunMinutes:null,runBand:null,hasResult:false,strengthBand:'never',recentStrengthDays:null};

let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
function onboard(name,body,{asOf,consents={COACHING:true,HEALTH_SIGNALS:false,LEARNING:false}}){
 const t=athlete({newId,id:'i101-'+name,start:asOf+'T12:00:00-03:00'});
 const answer=t.api.onboard({actor:t.actor,intake:JSON.parse(JSON.stringify(body)),consents,clientRequestId:name+'-1'});
 return {t,answer};
}
const summary=(t)=>{const o=t.it.read({actor:t.actor});if(!o.ok)return {};const p=o.doc.program;const w0=p?.weeks?.[0]?.sessions??[];
 return {weeks:p?.weeks?.length,phases:[...new Set((p?.weeks??[]).map(w=>w.phase).filter(Boolean))],week1:w0.map(s=>`${s.date} ${s.sport} ${s.role}`)}};

console.log('=== 0 replica == Swift golden (OnboardingTests.lucasGolden)');
{const src=fs.readFileSync(ROOT+'/ios/Packages/RepMileUI/Tests/RepMileUIUnitTests/OnboardingTests.swift','utf8');
 const golden=src.match(/static let lucasGolden = #"(.*?)"#/)[1];
 const mine=JSON.stringify(sorted(build(lucas,{athleteId:'i101-athlete',today:'2026-10-24',start:'2026-10-26'})));
 check('the JS replica encodes exactly the Swift golden answers',mine===golden);}

console.log('=== 1 personas the onboarding sends today');
for(const [name,d,asOf,start,expect] of [['lucas',lucas,'2026-10-24','2026-10-26',8],['marathon',marathon,'2026-11-07','2026-11-09',16],['marathon-prep',marathonPrep,'2026-11-07','2026-11-09',16]]){
 const a=build(d,{athleteId:'i101-'+name,today:asOf,start});
 const {t,answer}=onboard(name,intake(a,asOf,false),{asOf});
 const s=summary(t);
 console.log(`  ${name}: status=${answer.status} enrolled=${answer.enrolled} weeks=${a.weeks} phases=${s.phases?.join(',')}`);
 console.log(`    week 1: ${s.week1?.join(' | ')}`);
 check(`${name}: accepted (PROPOSED, enrolled)`,answer.ok&&answer.status==='PROPOSED'&&answer.enrolled!==false,JSON.stringify(answer.error??answer.missingInputs??''));
 check(`${name}: plan of ${expect} weeks`,s.weeks===expect&&a.weeks===expect);
 if(name==='marathon')check('marathon with every criterion: a race-shaped plan (specific/taper/race week)',s.phases.some(p=>['SPECIFIC','TAPER','RACE_WEEK'].includes(p)));
 if(name==='marathon-prep')check('marathon without the base: the preparatory plan (no specific, taper or race week)',!s.phases.some(p=>['SPECIFIC','TAPER','RACE_WEEK'].includes(p)));
 if(name==='lucas'){const pr=t.it.presentation({actor:t.actor}).readings?.runCalibration;check('lucas: calibrated by the 5 km result (31 "Ritmos calibrados")',pr?.capacity?.status==='CALIBRATED'&&pr?.paceBands?.EASY?.status==='AVAILABLE',pr?.capacity?.status);
  check('lucas: a 10 km estimate exists (31 "Capacidade atual nos 10 km")',pr?.estimates?.['10K']?.status==='AVAILABLE');}
}

console.log('=== 2 personas held by D03 (no plan length without a race): weeks=12 is a REPLAY ASSUMPTION (the engine default), never sent by the app');
for(const [name,d] of [['rafa',rafa],['marina',marina]]){
 const a=build(d,{athleteId:'i101-'+name,today:'2026-11-07',start:'2026-11-09',weeksOverride:12});
 const {t,answer}=onboard(name,intake(a,'2026-11-07',false),{asOf:'2026-11-07'});
 const s=summary(t);
 console.log(`  ${name}: run goal=${a.athlete.goals.run.kind} recent=${JSON.stringify(a.athlete.recent)} status=${answer.status}`);
 console.log(`    week 1: ${s.week1?.join(' | ')}`);
 check(`${name}: accepted once weeks is given`,answer.ok&&answer.status==='PROPOSED',JSON.stringify(answer.missingInputs??answer.error??''));
 if(name==='marina'){const w=t.doc().program.weeks[0].sessions.filter(x=>x.sport==='STRENGTH');
  check('marina (never trained, bodyweight): week-1 strength has no external load (25 note "prática com o peso do corpo")',w.length>0&&w.every(x=>(x.prescription?.exercises??[]).every(e=>!e.load||e.load.unit==='BODYWEIGHT'||e.load.value==null)),w.map(x=>x.role+':'+(x.prescription?.exercises??[]).map(e=>e.id).join('/')).join(' '));}
}

console.log('=== 3 outcomes the screens map');
{const clinical={...lucas,careNone:false,care:['persistentPain']};
 const r=onboard('clinical',intake(build(clinical,{athleteId:'i101-clinical',today:'2026-10-24',start:'2026-10-26'}),'2026-10-24',false),{asOf:'2026-10-24'}).answer;
 check('a marked sign: CLINICAL_HUMAN_REQUIRED (→ 838:3689)',r.status==='CLINICAL_HUMAN_REQUIRED',`status=${r.status} enrolled=${r.enrolled}`);
 const age=onboard('age16',intake(build({...lucas,age:16},{athleteId:'i101-age16',today:'2026-10-24',start:'2026-10-26'}),'2026-10-24',false),{asOf:'2026-10-24'}).answer;
 check('age 16: UNSUPPORTED, not enrolled (D16 → 838:4053)',age.status==='UNSUPPORTED'&&age.enrolled===false,`status=${age.status}`);
 const close=onboard('close',intake(build({...lucas,raceDay:'2026-10-30'},{athleteId:'i101-close',today:'2026-10-24',start:'2026-10-26'}),'2026-10-24',false),{asOf:'2026-10-24'}).answer;
 check('a race 4 days after the start: INVALID_INPUT (D04 → 838:3972)',close.status==='INVALID_INPUT',`status=${close.status}`);
 for(const codes of [['PREGNANCY'],['POSTPARTUM'],['PREGNANCY','POSTPARTUM']]){
  const p={...lucas,careNone:false,care:[],specialPopulation:codes};
  const x=onboard('sp-'+codes.join('-'),intake(build(p,{athleteId:'i101-sp',today:'2026-10-24',start:'2026-10-26'}),'2026-10-24',false),{asOf:'2026-10-24'}).answer;
  check(`D02 option ${JSON.stringify(codes)} (flags unanswered): UNSUPPORTED, not enrolled`,x.status==='UNSUPPORTED'&&x.enrolled===false,`status=${x.status}`);
 }}

console.log('=== 4 SSCTR C4: a clinical answer, then the same athlete onboarding again with "Nenhum destes"');
{const clinical={...lucas,careNone:false,care:['persistentPain']};
 const t=athlete({newId,id:'i101-c4',start:'2026-10-24T12:00:00-03:00'});
 const first=t.api.onboard({actor:t.actor,intake:intake(build(clinical,{athleteId:'i101-c4',today:'2026-10-24',start:'2026-10-26'}),'2026-10-24',false),consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c4-1'});
 const again=t.api.onboard({actor:t.actor,intake:intake(build(lucas,{athleteId:'i101-c4',today:'2026-10-24',start:'2026-10-26'}),'2026-10-24',false),consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'c4-2'});
 console.log(`  first: ${first.status} enrolled=${first.enrolled} · resubmitted with "Nenhum destes": ${again.status} enrolled=${again.enrolled}`);
 check('the engine keeps no record of the clinical answer at enrolment (CLINICAL_HUMAN_REQUIRED, not enrolled)',first.status==='CLINICAL_HUMAN_REQUIRED'&&first.enrolled===false);
 check('so a resubmission with other answers WOULD be enrolled: the app must never resend a held draft (OnboardingViewModel: heldForSafety)',again.status==='PROPOSED'&&again.enrolled!==false,`status=${again.status}`);}

console.log('=== 5 SSCTR C1: a never-trained strength athlete, week 1 and week 2 strength, by strength days and equipment');
{const EQ={'full gym':{strengthPlace:'fullGym',gymItems:[]},'dumbbells':{strengthPlace:'home',gymItems:['DUMBBELLS']},'bodyweight':{strengthPlace:'bodyweightOnly',gymItems:[]}};
 const DAYS={1:[2],2:[0,2],3:[0,2,4]};
 // The note's two facts: week 1 is bodyweight practice only, and week 2 carries external loads.
 const bodyweightOnly=ss=>ss.every(x=>(x.prescription?.exercises??[]).every(e=>e.load?.unit==='BODYWEIGHT'));
 const externalLoads=ss=>ss.some(x=>(x.prescription?.exercises??[]).some(e=>e.load&&e.load.unit!=='BODYWEIGHT'));
 let row=0;
 for(const [eqName,eq] of Object.entries(EQ))for(const [n,days] of Object.entries(DAYS)){
  const d={...lucas,...eq,strengthBand:'never',recentStrengthDays:null,strengthDays:days,runDays:[1,3,5,6].filter(x=>!days.includes(x)||x===3),careNone:true};
  if(!d.runDays.includes(d.longRunDay))d.longRunDay=d.runDays.at(-1);
  const a=build(d,{athleteId:'i101-c1-'+(++row),today:'2026-10-24',start:'2026-10-26'});
  const {t,answer}=onboard('c1-'+row,intake(a,'2026-10-24',false),{asOf:'2026-10-24'});
  if(answer.status!=='PROPOSED'){check(`C1 ${n} day(s) × ${eqName}: accepted`,false,answer.status);continue;}
  const w=k=>t.doc().program.weeks[k].sessions.filter(x=>x.sport==='STRENGTH');
  const w1=w(0),w2=w(1);
  const describe=ss=>ss.map(x=>x.role+':'+(x.prescription?.exercises??[]).map(e=>e.id+(e.load?.value!=null?`@${e.load.value}${e.load.unit}`:e.load?.mode?`@${e.load.mode}`:'')).join('/')).join(' ');
  console.log(`  ${n} day(s) × ${eqName}: week 1 = ${describe(w1)}`);
  console.log(`  ${''.padStart(String(n).length)}          week 2 = ${describe(w2)}`);
  const note=Number(n)===1&&eqName!=='bodyweight',truth=bodyweightOnly(w1)&&externalLoads(w2);
  check(`${n} day(s) × ${eqName}: the 25 note is shown (${note}) exactly when it is true (${truth})`,note===truth);
 }
 check('C1 matrix: 1/2/3 strength days × full gym, dumbbells, bodyweight',row===9);}

console.log('=== 6 #126: the four 06 strength-aim lines, every prescribed week of 8 cases');
{const V={'full gym 3 days':{},'full gym 2 days':{strengthDays:[0,2]},'full gym 1 day':{strengthDays:[2]},'dumbbells':{strengthPlace:'home',gymItems:['DUMBBELLS']},
  'bodyweight only':{strengthPlace:'bodyweightOnly'},'beginner (gym)':{strengthBand:'never',recentStrengthDays:null},
  'beginner (bodyweight)':{strengthBand:'never',recentStrengthDays:null,strengthPlace:'bodyweightOnly'},'strength only':{train:'strengthOnly'}};
 const weeks={};const ok={H:0,R:0,G:0,M:0,S:0};let n=0;
 const raceWeekSame=[];
 for(const [vn,ov] of Object.entries(V)){n++;const W={},RW={},ALL={};
  for(const aim of ['STRENGTH','HYPERTROPHY','GENERAL','MAINTAIN']){
   const a=build({...lucas,...ov,strengthAim:aim},{athleteId:'i101-126-'+(++seq),today:'2026-10-24',start:'2026-10-26'});
   const {t,answer}=onboard('126-'+seq,intake(a,'2026-10-24',false),{asOf:'2026-10-24'});
   check(`${vn} · ${aim}: accepted`,answer.status==='PROPOSED',answer.status);
   // The race week (one short lower-body session, the same for every aim) is the race, not the aim's training: checked apart below.
   const all=t.doc().program.weeks;RW[aim]=all.filter(w=>w.phase==='RACE_WEEK').flatMap(w=>w.sessions.filter(x=>x.sport==='STRENGTH'&&x.prescription));
   const shape=ss=>{const ex=ss.flatMap(x=>x.prescription.exercises);return {rir:ex.map(e=>e.rir),modes:new Set(ss.map(x=>x.prescription.goalMode)),rules:ex.map(e=>e.load?.rule??'')};};
   ALL[aim]=all.map(w=>w.sessions.filter(x=>x.sport==='STRENGTH'&&x.prescription)).filter(ss=>ss.length).map(shape);
   W[aim]=all.filter(w=>w.phase!=='RACE_WEEK').map(w=>w.sessions.filter(x=>x.sport==='STRENGTH'&&x.prescription)).filter(ss=>ss.length).map(ss=>{const ex=ss.flatMap(x=>x.prescription.exercises);
    return {sets:ex.reduce((q,e)=>q+e.sets,0),rir:ex.map(e=>e.rir),reps:ex.map(e=>e.reps).join('/'),regions:new Set(ex.map(e=>e.region)),modes:new Set(ss.map(x=>x.prescription.goalMode)),
     rules:ex.map(e=>e.load?.rule??'')};});}
  weeks[vn]=W;const k=[...W.HYPERTROPHY.keys()];
  const rw=a=>JSON.stringify(RW[a].map(x=>x.prescription.exercises.map(e=>e.id+e.sets)));raceWeekSame.push(rw('HYPERTROPHY')===rw('GENERAL'));
  // Hipertrofia "mais séries que no objetivo Geral, sempre sobrando algumas repetições"
  if(k.every(i=>W.HYPERTROPHY[i].sets>W.GENERAL[i].sets))ok.H++;
  if(ALL.HYPERTROPHY.every(w=>w.rir.every(r=>r>=2)))ok.R++;
  // Geral "Treina o corpo todo, com progressão gradual."
  // "progressão gradual" without any log (the 835:2349 note: otherwise "com uma rotina gradual"): the programmed repetitions rise across the plan.
  const topReps=w=>Math.max(...w.reps.split('/').map(Number));
  if(W.GENERAL.every(w=>['LOWER','UPPER','CORE'].every(r=>w.regions.has(r))&&!w.modes.has('HOLD'))&&topReps(W.GENERAL.at(-1))>topReps(W.GENERAL[0]))ok.G++;
  // Manutenção "Prioriza manter seu nível atual, sem buscar aumentar as cargas."
  if(ALL.MAINTAIN.every(w=>w.modes.size===1&&w.modes.has('HOLD')&&w.rules.every(r=>!/add the smallest|increase the load|add load/i.test(r))))ok.M++;
  // Força "Foco em desenvolver força": the load-development mode every week
  if(ALL.STRENGTH.every(w=>w.modes.size===1&&w.modes.has('LOAD')))ok.S++;
  console.log(`  ${vn}: sets/week H ${W.HYPERTROPHY.map(w=>w.sets).join(',')} · G ${W.GENERAL.map(w=>w.sets).join(',')} · M ${W.MAINTAIN.map(w=>w.sets).join(',')} · S ${W.STRENGTH.map(w=>w.sets).join(',')}`);}
 check('Hipertrofia "mais séries que no objetivo Geral": every prescribed week before the race week (weeks 1–7), every case',ok.H===n,`${ok.H}/${n}`);
 check('Hipertrofia "sempre sobrando algumas repetições": RIR >= 2 in every prescribed week, race week included (weeks 1–8), every case',ok.R===n,`${ok.R}/${n}`);
 check('Geral "Treina o corpo todo, com progressão gradual.": lower, upper and core, never HOLD, programmed reps rise with no log, every prescribed week before the race week (weeks 1–7), every case',ok.G===n,`${ok.G}/${n}`);
 check('race week (week 8): the same short lower-body session for Hipertrofia and Geral in every case, so neither comparison line describes it',raceWeekSame.every(Boolean));
 check('Manutenção "Prioriza manter seu nível atual, sem buscar aumentar as cargas.": HOLD with no load increase, every prescribed week, race week included (weeks 1–8), every case',ok.M===n,`${ok.M}/${n}`);
 check('Força "Foco em desenvolver força": the LOAD development mode, every prescribed week, race week included (weeks 1–8), every case',ok.S===n,`${ok.S}/${n}`);
 // "com repetições ajustadas ao seu equipamento": the same aim and days give other repetitions with bodyweight only than with the full gym.
 const g=weeks['full gym 3 days'].STRENGTH,b=weeks['bodyweight only'].STRENGTH,gb=weeks['beginner (gym)'].STRENGTH,bb=weeks['beginner (bodyweight)'].STRENGTH;
 check('Força "com repetições ajustadas ao seu equipamento": bodyweight-only repetitions differ from the full gym (trained and beginner)',
  g.some((w,i)=>b[i]&&w.reps!==b[i].reps)&&gb.some((w,i)=>bb[i]&&w.reps!==bb[i].reps));}

console.log('=== 7 #120 item 10 B: Lucas with a "Teste" result');
{const d={...lucas,resultMeasure:'test'};const a=build(d,{athleteId:'i101-teste',today:'2026-10-24',start:'2026-10-26'});
 check('no anchor is sent, and no MANUAL measurement',a.athlete.performanceAnchors.length===0&&!JSON.stringify(a).includes('MANUAL'));
 const {t,answer}=onboard('teste',intake(a,'2026-10-24',false),{asOf:'2026-10-24'});
 check('accepted by the engine (the onboarding is not held)',answer.status==='PROPOSED',answer.status);
 const off={...lucas,hasResult:false};const b=build(off,{athleteId:'i101-teste-none',today:'2026-10-24',start:'2026-10-26'});
 const r2=onboard('teste-none',intake(b,'2026-10-24',false),{asOf:'2026-10-24'});
 const strip=x=>JSON.stringify(x.t.doc().program.weeks.map(w=>w.sessions.filter(s=>s.sport==='RUN').map(s=>s.prescription)));
 check('the plan is the same as with no result at all (nothing calibrated by the Teste)',strip({t})===strip(r2));}

console.log('=== 8 #120 copy: 23, 24 Teste, 25 beginner');
{const cal=d=>{const a=build(d,{athleteId:'i101-c8-'+(++seq),today:'2026-10-24',start:'2026-10-26'});const {t,answer}=onboard('c8-'+seq,intake(a,'2026-10-24',false),{asOf:'2026-10-24'});
  return {status:answer.status,cap:t.it.presentation({actor:t.actor}).readings?.runCalibration?.capacity?.status};};
 // 23 (QRE P2-1, the shortest true conditional): "Com uma prova ou pista recente, feita sem dor, o plano pode começar com faixas de ritmo ao lado do esforço."
 for(const [m,ov] of [['official 5 km',{}],['track 5 km',{resultMeasure:'track'}],['official 10 km',{resultDistance:'10K',resultMinutes:45,resultSeconds:0}],
   ['official half marathon',{resultDistance:'HALF_MARATHON',resultHours:1,resultMinutes:45,resultSeconds:0}]]){
  const r=cal({...lucas,...ov});check(`23 a recent ${m} finished without pain is calibrated (6 days old)`,r.status==='PROPOSED'&&r.cap==='CALIBRATED',r.cap);}
 // Outside the sentence's conditions the plan calibrates less or nothing, which "recente", "sem dor" and "pode" leave open.
 for(const [m,ov,want] of [['finished with pain',{resultTolerated:false},'NONE'],['2 months old',{resultDay:'2026-08-24'},'PRESUMED'],
   ['4 months old',{resultDay:'2026-06-24'},'NONE'],['5 months old',{resultDay:'2026-05-24'},'NONE'],
   ['a marathon (not converted downward)',{resultDistance:'MARATHON',resultHours:3,resultMinutes:40,resultSeconds:0},'NONE']]){
  const r=cal({...lucas,...ov});check(`23 ${m}: ${want}, not CALIBRATED`,r.status==='PROPOSED'&&r.cap===want,String(r.cap));}
 const tr=cal({...lucas,resultMeasure:'test'});check('24 "O teste fica registrado, mas não calibra o plano nesta versão.": Teste is not calibrated',tr.status==='PROPOSED'&&tr.cap!=='CALIBRATED',String(tr.cap));
 const EQ={'full gym':{strengthPlace:'fullGym',gymItems:[]},'dumbbells':{strengthPlace:'home',gymItems:['DUMBBELLS']},'bodyweight':{strengthPlace:'bodyweightOnly',gymItems:[]}};
 let ok=0,n=0;
 for(const [eqName,eq] of Object.entries(EQ))for(const days of [[2],[0,2],[0,2,4]]){n++;
  const d={...lucas,...eq,strengthBand:'never',recentStrengthDays:null,strengthDays:days,runDays:[1,3,5,6].filter(x=>!days.includes(x)||x===3),careNone:true};
  if(!d.runDays.includes(d.longRunDay))d.longRunDay=d.runDays.at(-1);
  const a=build(d,{athleteId:'i101-c8b-'+n,today:'2026-10-24',start:'2026-10-26'});const {t,answer}=onboard('c8b-'+n,intake(a,'2026-10-24',false),{asOf:'2026-10-24'});
  if(answer.status!=='PROPOSED'){check(`25 ${days.length} day(s) × ${eqName}: accepted`,false,answer.status);continue;}
  const first=t.doc().program.weeks[0].sessions.find(x=>x.sport==='STRENGTH');const p0=first.prescription;
  // "prática curta": an establishment (practice) session, shorter than the strength minutes the athlete gave (11), all bodyweight.
  const bw=p0.exercises.every(e=>e.load?.unit==='BODYWEIGHT'),short=p0.establishment===true&&p0.durationMinutes<d.strengthMinutes;
  console.log(`  25 ${days.length} day(s) × ${eqName}: first session ${p0.durationMinutes} of ${d.strengthMinutes} min, practice ${p0.establishment}, bodyweight ${bw}`);
  if(bw&&short)ok++;}
 check('25 "Sem carga conhecida, a primeira sessão de força é uma prática curta com o peso do corpo": true in every case',ok===n&&n===9,`${ok}/${n}`);}

console.log('=== 9 SSCTR N1: 10 strength minutes (screen 11 allows it)');
{const a=build({...lucas,strengthMinutes:10},{athleteId:'i101-n1',today:'2026-10-24',start:'2026-10-26'});
 const {t,answer}=onboard('n1',intake(a,'2026-10-24',false),{asOf:'2026-10-24'});
 check('10 strength minutes: accepted and enrolled',answer.status==='PROPOSED'&&answer.enrolled!==false,answer.status);
 const str=t.doc().program.weeks.flatMap(w=>w.sessions).filter(x=>x.sport==='STRENGTH');
 check('every strength slot of every week is REST_BY_DESIGN with no prescription (the engine prescribes no strength)',str.length>0&&str.every(x=>x.role==='REST_BY_DESIGN'&&x.prescription===null),`${str.length} slots`);
 console.log('  engine explanation: '+str[0]?.explanation);
 const prescribed=x=>x.prescription!==null&&x.role!=='REST_BY_DESIGN';
 const w0=t.doc().program.weeks[0].sessions;
 check('31/34 counting rule (prescribed, not REST_BY_DESIGN): 4 runs and 0 strength in week 1',w0.filter(x=>x.sport==='RUN'&&prescribed(x)&&x.role!=='WALK').length===4&&w0.filter(x=>x.sport==='STRENGTH'&&prescribed(x)).length===0);
 const b=build(lucas,{athleteId:'i101-n1b',today:'2026-10-24',start:'2026-10-26'});const l=onboard('n1b',intake(b,'2026-10-24',false),{asOf:'2026-10-24'}).t;
 check('the same rule with 55 minutes: 3 strength sessions in week 1',l.doc().program.weeks[0].sessions.filter(x=>x.sport==='STRENGTH'&&prescribed(x)).length===3);}

console.log(failures?`\n${failures} FAILED`:'\nall checks passed');
process.exit(failures?1:0);
