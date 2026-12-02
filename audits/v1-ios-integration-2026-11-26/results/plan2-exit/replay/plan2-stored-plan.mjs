// CCP-PLAN-2 phase A (#151): a plan stored by the R6 build (integration without planQuality), then its first weekly review by the app's integration
// (planQuality:true) on the same store. Run from the repository root: node audits/v1-ios-integration-2026-11-26/results/plan2-exit/replay/plan2-stored-plan.mjs
import * as S from '../../../../../CoachingCore/src/v1-safety-index.mjs';
import {createIntegration,memoryStore,ELIG} from '../../../../../CoachingCore/test/v1int-helpers.mjs';
import {PROFILES} from '../../../../../CoachingCore/test/v1plan2-profiles.mjs';
import {createHash} from 'node:crypto';
const d=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex').slice(0,12);
const store=memoryStore();let clock=Date.parse('2026-11-25T12:00:00-03:00');const actor={athleteId:'p-intermediate'};
const old=createIntegration({store,key:'k',clock:()=>clock,engine:S});
const e=old.enroll({actor,intake:structuredClone(PROFILES.INTERMEDIATE_HYBRID),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:true}});
const before=old.read({actor}).doc;
const neu=createIntegration({store,key:'k',clock:()=>clock,engine:S,planQuality:true});
clock=Date.parse('2026-12-06T20:00:00-03:00');
const r=neu.submit({actor,clientRequestId:'w0',expectedVersion:before.version,review:{kind:'WEEKLY_REVIEW',eligibility:ELIG('2026-12-06'),observations:[]}});
const after=neu.read({actor}).doc;
const sum=(p,w)=>p.weeks[w].sessions.filter(s=>s.prescription).map(s=>s.sport==='RUN'?s.role[0]+s.prescription.durationMinutes:'S'+s.prescription.exercises.map(x=>x.sets+'x'+x.reps).join('/')).join(' ');
console.log('review ok',r.ok,r.error?.code??'', 'phases before',before.program.phases.phases.slice(0,4).join(','),'after',after.program.phases.phases.slice(0,4).join(','));
console.log('w0 same', d(before.program.weeks[0])===d(after.program.weeks[0]));
console.log('ruleView before',before.program.ruleView??'none','after',after.program.ruleView,'| PLAN_RULES_UPDATED',after.program.negotiation.filter(n=>n.id==='PLAN_RULES_UPDATED').length);
for(const w of [1,2,3])console.log('w'+(w+1),'before',sum(before.program,w),'| after',sum(after.program,w));
