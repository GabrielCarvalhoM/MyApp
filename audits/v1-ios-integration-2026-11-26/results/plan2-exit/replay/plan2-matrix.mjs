// CCP-PLAN-2 phase A (#151; Founder addendum 01/12): the plan-quality matrix, whole plan and its evolution, for every synthetic profile, under the
// R6 view and under the plan-quality view. Run from the repository root: node audits/v1-ios-integration-2026-11-26/results/plan2-exit/replay/plan2-matrix.mjs
import * as S from '../../../../../CoachingCore/src/v1-safety-index.mjs';
import {PROFILES} from '../../../../../CoachingCore/test/v1plan2-profiles.mjs';
const short=p=>p.slice(0,3);
function line(p){
 const run=p.weeks.map((w,i)=>`W${i+1}[`+w.sessions.filter(s=>s.sport==='RUN'&&s.prescription).map(s=>{const x=s.prescription;return s.role==='QUALITY'?x.family[0]+(x.work?`${x.work.repetitions}x${x.work.workMinutes}`:''):s.role==='LONG'?'L'+x.durationMinutes:s.role==='WALK_JOG'?'wj':s.role==='WALK'?'w':s.role==='RACE'?'RACE':'e'+x.durationMinutes+(x.strides?'+s'+x.strides.repetitions:'');}).join(',')+']').join(' ');
 const str=p.weeks.map((w,i)=>{const ss=w.sessions.filter(s=>s.sport==='STRENGTH'&&s.prescription);if(!ss.length)return `W${i+1}[-]`;const m=ss.flatMap(s=>s.prescription.exercises.filter(e=>e.role==='MAIN'));const a=ss.flatMap(s=>s.prescription.exercises.filter(e=>e.role!=='MAIN'));const mm=m[0];return `W${i+1}[${Math.round(ss.reduce((n,s)=>n+s.prescription.durationMinutes,0)/ss.length)}' main ${mm?`${mm.sets}x${mm.reps}@${mm.rir}`:'-'} acc ${a[0]?`${a[0].sets}x${a[0].reps}`:'-'}${ss.some(s=>s.reasonCodes)?' trim':''}]`;}).join(' ');
 return {run,str};
}
for(const [name,i] of Object.entries(PROFILES)){
 const sc=i.schedule;console.log(`== ${name}: goals run=${i.athlete.goals.run.kind}${i.athlete.goals.run.event?' '+i.athlete.goals.run.event.kind:''} strength=${i.athlete.goals.strength}; run days ${sc.runDays.length} (${sc.runMinutes}'/${sc.longRunMinutes}'), strength days ${sc.strengthDays.length} (${sc.strengthMinutes}'), equipment ${i.athlete.equipment.length?i.athlete.equipment.join('+'):'none'}`);
 for(const [view,o] of [['R6',{}],['PLAN-2A',{planQuality:true}]]){
  const p=S.generateProgram(structuredClone(i),o).program;if(!p){console.log(`  ${view}: no plan`);continue;}
  const {run,str}=line(p),neg=p.negotiation.map(x=>x.id).filter(x=>/LONG_RUN_CAPPED|QUALITY_NEEDS|STRENGTH_DAYS/.test(x));
  console.log(`  ${view}: run ${p.capability.run.class}, strength ${p.capability.strength.class}; phases ${p.phases.phases.map(short).join(' ')}${neg.length?'; '+neg.join(', '):''}`);
  console.log(`   run  ${run}`);console.log(`   str  ${str}`);
 }
}
