// RepMile #158 engine replay (read-only; in-memory store; synthetic athlete = the Figma persona Lucas; no personal data). Each intake is the
// JSON the new onboarding encodes (`OnboardingDraft.build`, pinned by OnboardingIntakeFieldsTests and the golden of OnboardingTests), sent to
// the real engine through the integration boundary (`api.onboard`, as front A's host calls it). Usage: node i158-onboarding-fields.mjs <repo root>
import fs from 'node:fs';
const ROOT=process.argv[2];
const {athlete}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const golden=JSON.parse(fs.readFileSync(ROOT+'/ios/Packages/RepMileUI/Tests/RepMileUIUnitTests/OnboardingTests.swift','utf8').match(/static let lucasGolden = #"(.*?)"#/)[1]);
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;let failures=0;
const check=(l,c)=>{console.log(`  ${c?'PASS':'FAIL'} ${l}`);if(!c)failures++;};
const clone=x=>JSON.parse(JSON.stringify(x));
function send(name,mut){const g=clone(golden);mut(g);
 const intake={version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:'2026-10-24',startDate:g.startDate,...(g.weeks?{weeks:g.weeks}:{}),timezoneOffsetMinutes:-180,learningConsent:false,athlete:g.athlete,schedule:g.schedule};
 const t=athlete({newId,id:'i158-'+name,weeks:g.weeks??12,start:'2026-10-24T12:00:00-03:00'});
 const o=t.api.onboard({actor:t.actor,intake,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:false},clientRequestId:'i158-'+name});
 const v=o.ok&&o.enrolled!==false?t.api.plan({actor:t.actor}).view:null,p=v?t.it.presentation({actor:t.actor}):null;
 console.log(`${name}: status=${o.status} enrolled=${o.enrolled} missing=${JSON.stringify(o.missingInputs??[])} weeks=${v?.weeks??'-'} sports=${v?Object.entries(v.sports).map(([k,s])=>k+':'+(s.programmed?'on':'off')).join(','):'-'} goal=${JSON.stringify(p?.readings?.runCalibration?.goal?.relation??null)}`);
 return {o,v,p};}
// The answers of the flow (OnboardingDraft.build): what was asked, nothing else.
const strengthOnly=g=>{g.athlete.goals={run:{kind:'NONE'},strength:'STRENGTH'};delete g.athlete.runTrainingMonths;g.athlete.performanceAnchors=[];
 g.athlete.recent={strengthDaysPerWeek:3};g.schedule={strengthDays:[0,2,3],strengthMinutes:55,runDays:[],strengthTurn:'AM'};delete g.weeks;};
const pain=g=>{g.athlete.eligibility={assessedAt:'2026-10-24',pain:true};delete g.athlete.specialPopulation;};
{const r=send('lucas',()=>{});check('Lucas (time goal 44.5, conditions []): PROPOSED, the goal read back',r.o.status==='PROPOSED'&&r.p?.readings?.runCalibration?.goal?.goalSeconds===2670);}
{const r=send('strength-only',strengthOnly);check('Só força: PROPOSED, running not programmed, the engine\'s 12 weeks',r.o.status==='PROPOSED'&&r.v.sports.RUN?.programmed===false&&r.v.weeks===12);}
{const r=send('run-only',g=>{g.athlete.goals.strength='NONE';delete g.athlete.strengthTrainingMonths;g.athlete.equipment=[];delete g.athlete.recent.strengthDaysPerWeek;
 g.schedule={runDays:[1,3,5,6],runMinutes:60,longRunMinutes:100,longRunDay:5,runTurn:'PM',strengthDays:[]};});
 check('Só corrida: PROPOSED, strength not programmed',r.o.status==='PROPOSED'&&r.v.sports.STRENGTH?.programmed===false);}
{const r=send('no-race',g=>{g.athlete.goals.run={kind:'REGULAR'};delete g.weeks;});check('Sem prova (REGULAR): PROPOSED, 12 weeks',r.o.status==='PROPOSED'&&r.v.weeks===12);}
{const r=send('stopped-two-days',g=>{g.athlete.goals.run={kind:'GENERAL'};delete g.weeks;g.athlete.runTrainingMonths=0;g.athlete.performanceAnchors=[];
 g.athlete.recent={strengthDaysPerWeek:3,runDaysPerWeek:2};});check('Já corri e parei, 2 dias (minutes omitted): PROPOSED',r.o.status==='PROPOSED');}
{const r=send('strength-only-pain',g=>{strengthOnly(g);pain(g);});check('#158 repro, Só força + Dor hoje: CLINICAL_HUMAN_REQUIRED, not enrolled',r.o.status==='CLINICAL_HUMAN_REQUIRED'&&r.o.enrolled===false);}
{const r=send('no-race-pain',g=>{g.athlete.goals.run={kind:'REGULAR'};delete g.weeks;pain(g);});check('Sem prova + dor: CLINICAL_HUMAN_REQUIRED',r.o.status==='CLINICAL_HUMAN_REQUIRED'&&r.o.enrolled===false);}
{const r=send('pregnancy-item-pain',pain);check('Gestação/parto (not stated, key omitted) + dor: CLINICAL_HUMAN_REQUIRED (screened first)',r.o.status==='CLINICAL_HUMAN_REQUIRED'&&r.o.enrolled===false);}
{const r=send('clinical-aims-unanswered',g=>{g.athlete.goals={run:{kind:'NONE'},strength:'NONE'};g.athlete.equipment=[];g.athlete.performanceAnchors=[];pain(g);});
 check('Clinical path with the required keys unanswered (NONE / []): CLINICAL_HUMAN_REQUIRED, not enrolled (QRE #169 P3)',r.o.status==='CLINICAL_HUMAN_REQUIRED'&&r.o.enrolled===false);}
console.log(failures?`FAILURES ${failures}`:'ALL PASS');process.exit(failures?1:0);
