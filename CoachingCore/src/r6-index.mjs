import {generateProgram as generateColdProgram,validProgram as validColdProgram,programHash,SESSION_NAMESPACE} from './r6-program.mjs';
import {evaluateProgram as evaluateColdProgram} from './r6-adaptation.mjs';
import {generateLegacyProgram,evaluateLegacyProgram,validLegacyProgram,LEGACY_PROGRAM_VERSION} from './r6-legacy.mjs';
import {hash,clone,freeze} from './value.mjs';
import {restartIntake,readReadiness,signsYesIn,signRoute,READINESS_SIGNS} from './v1-f08.mjs';
import {RESTART_FACTS,canonicalizeIntake} from './r6-intake.mjs';
import {screenInterruptionReason} from './r6-clinical.mjs';
import {utcTimestamp} from './r6-provenance.mjs';
export {canonicalizeIntake} from './r6-intake.mjs';
export {programHash,PROGRAM_VERSION} from './r6-program.mjs';
export {REVIEW_VERSION,REVIEW_KINDS} from './r6-adaptation.mjs';
export {createLearningModel,updateLearningModel,validateLearningModel,evidenceFor,preferredArrangement} from './r6-learning.mjs';
export {normalizeObservations} from './r6-provenance.mjs';
export {chooseBalanced,interferenceCosts} from './r6-balanced.mjs';
export {stimulusOf} from './r5-observation.mjs';
export {LEGACY_PROGRAM_VERSION};
/** Public R6 entrypoint. R5-INPUT-1 replays the frozen R5 contract with R6 corrections; R6-INTAKE-1 is the onboarding-like cold start. */
export function generateProgram(input,options={}){
 return input?.version==='R5-INPUT-1'?generateLegacyProgram(input,options):generateColdProgram(input,options);
}
export function evaluateProgram(program,review,options={}){
 if(program?.version===LEGACY_PROGRAM_VERSION)return evaluateLegacyProgram(program,review,options);
 if(program?.version==='R6-PROGRAM-1')return evaluateColdProgram(program,review,options);
 return freeze({runtimeVersion:'R6-1',mode:'SHADOW',status:'HOLD',action:'HOLD',reason:'Unknown program version',applied:false,proposal:null,officialPlanState:clone(review?.officialPlanState??null),appliedState:clone(review?.officialPlanState??null)});
}
export const validProgram=p=>validColdProgram(p)||validLegacyProgram(p);
export function sessionContext(program,session){
 return {family:session.prescription.family,modality:session.prescription.modality,phase:program.weeks[session.weekIndex]?.phase,arrangement:session.arrangement??program.selectedScheduleId??program.weeks[session.weekIndex]?.arrangementId??'CHOSEN_DAYS',doseKey:session.plannedPrescriptionHash??hash(session.prescription),equipment:clone(session.prescription.equipment??[]),priority:program.goal?.priority??'DYNAMIC_GOALS'};
}
/**
 * V1CP F08 Situation 3 (DR-148 path 3; PCG-V1CP-F08 RC-11, RC-14): a new plan after a long interruption, from the athlete's updated facts and the
 * carried record. A clinical hold still standing needs the readiness declaration first; otherwise the existing cold start builds the plan (the
 * pause read from the record, the restrictions in force carried), and the record is returned unchanged with prior capacity as context only.
 */
export function restartProgram({intake,record=[],referenceState=null,asOf=null,athleteId=null},options={}){
 const stopped=(status,reason,missingInputs=[],extra={})=>freeze({runtimeVersion:'R6-1',mode:'SHADOW',status,reason,missingInputs,program:null,applied:false,carriedRecord:clone(Array.isArray(record)?record:[]),...extra});
 // V1CP Fix-Forward SB-5 (SEC-V1CPR-04): a restart returns a status, never an exception (QRE-R6-10); a malformed input holds, naming only its class.
 try{
  const r=restartIntake({intake,record,referenceState,asOf:asOf??intake?.asOf,athleteId,screen:i=>screenInterruptionReason({reason:i?.reason,reasonCategory:i?.reasonCategory,nonclinical:i?.nonclinical??null,clinicalReason:i?.clinicalReason??null})});
  if(r.status!=='READY')return stopped(r.status,r.reason,r.missingInputs??[],r.unreadable?{unreadable:clone(r.unreadable)}:{});
  // V1 Core Safety & Lifecycle (QRE-AIF-02): the new plan's session namespace, from the athlete's updated facts as sent and the restart's decision
  // instant (UTC): two restarts of one athlete never share a session id, and the same restart (the same facts at the same instant) gives the same
  // plan, whatever form the carried record holds its facts in (nothing read from the record enters it).
  const at=typeof (asOf??intake?.asOf)==='string'?(utcTimestamp(asOf??intake.asOf)??String(asOf??intake.asOf)):null;
  const ns='r'+hash({intake:intake??null,at}).slice(0,10);
  const g=generateProgram(r.intake,{...options,[RESTART_FACTS]:r.facts,[SESSION_NAMESPACE]:ns});
  return freeze({...g,restart:{carriedRecord:r.carried.record,priorCapacity:r.carried.priorCapacity,boundedByRecord:r.carried.boundedByRecord??[],note:r.carried.note}});
 }catch(e){return stopped('HOLD','The restart facts could not be read: no new plan is made from them; send the updated facts and the record as kept',[],{errors:['malformed:'+(e?.constructor?.name??'Error')]});}
}

// ---------- CCP-D24 (#125, Founder decision 7290226609; SSCTR_MINIMAL_RETURN.md section 3): the return from an onboarding retention ----------
export const RETENTION_RETURN_VERSION='D24-RETENTION-RETURN-1';
/** Merged answers M1, M2 and M4 (SSCTR section 1): a contract change Core and SEC validate first, so they are read only with this option set to
 * true (off by default: every key is asked on its own, the SSCTR's safe fallback). A symbol: never in JSON, never set by a client. */
export const RETENTION_MERGES=Symbol('CCP-D24 merged answers (pending Core and SEC validation)');
export const MERGE_VERSION='D24-MERGE-1';
const CARE_KEYS=['pain','persistentPain','injury','illness','functionalLimitation','clinicalConcern'];
const isObject=o=>!!o&&typeof o==='object'&&!Array.isArray(o);
/**
 * A first plan for an athlete whose onboarding was retained (no plan, no record): `intake` is the onboarding intake with the six Cuidados items
 * answered again (athlete.eligibility) and the current exposure; `retentionReturn` = {readiness:{warningSigns, declaredRecovered, sports},
 * mergedAnswers?}; `eventId` and `asOf` are custody's. One decision, in this order (SSCTR section 3):
 *  1. a sign of URGENT_SIGNS answered yes: CLINICAL_HUMAN_REQUIRED at URGENT_CARE_ADVISED, whatever else is missing or refused;
 *  2. any other yes (a sign, a Cuidados item, a clinical pause cause): CLINICAL_HUMAN_REQUIRED at the highest level of the items answered yes;
 *  3. the intake outside the V1 scope or malformed: its own status (UNSUPPORTED, INVALID_INPUT), as a first plan answers it;
 *  4. an item missing or outside the form (returnSpeed, hold, exercise-response items, free text, a sport the plan does not program): ASK;
 *  5. recovery not declared, or no programmed sport declared ready: NOT_READY_TO_RETURN (no question asked again);
 *  6. READY: the intake to plan from (the merged answers expanded, when enabled) and its readiness restart facts, which the caller hands to the
 *     composed generateProgram under RESTART_FACTS: the MODERATE floor (fromRetention, never fromRecord), the sports not ready left out, the
 *     strength restrictions in force, the pause read as answered by the declaration. The plan is made by the same composed engine as every first
 *     plan (strength rules, run calibration and formats, heart-rate profile).
 * Nothing here plans or records: custody makes the plan and stores it with the declaration, in one commit, only when the plan is PROPOSED.
 */
export function retentionReturnDecision({intake,retentionReturn,eventId,asOf=null}={},options={}){
 const stopped=(status,reason,missingInputs=[],extra={})=>freeze({runtimeVersion:'R6-1',mode:'SHADOW',status,reason,missingInputs,program:null,applied:false,...extra});
 try{
  const rr=retentionReturn,unrec=[];
  if(!isObject(rr))return stopped('ASK','Answer the return form: each warning sign, that you recovered, and for each sport of your plan whether you are ready to train again',['retentionReturn']);
  if(Object.keys(rr).some(k=>!['readiness','mergedAnswers'].includes(k)))unrec.push('retentionReturn.unrecognized');
  const r0=isObject(rr.readiness)?rr.readiness:{};
  // The return form holds no speed, no hold reference, no exercise-response item and no free text (SSCTR section 3, Entrada).
  for(const k of Object.keys(r0))if(!['warningSigns','declaredRecovered','sports'].includes(k))unrec.push(['returnSpeed','hold','exerciseResponse'].includes(k)?'retentionReturn.readiness.'+k:'retentionReturn.readiness.unrecognized');
  let readiness={warningSigns:isObject(r0.warningSigns)?{...r0.warningSigns}:r0.warningSigns,declaredRecovered:r0.declaredRecovered,sports:isObject(r0.sports)?JSON.parse(JSON.stringify(r0.sports)):r0.sports};
  let el=isObject(intake?.athlete?.eligibility)?{...intake.athlete.eligibility}:intake?.athlete?.eligibility,merged=null;
  const c0=canonicalizeIntake(intake),programmed=[...(c0.canonical?.goals?.run?.kind&&c0.canonical.goals.run.kind!=='NONE'&&c0.canonical.schedule?.runDays?.length?['RUN']:[]),...(c0.canonical?.goals?.strength?.kind&&c0.canonical.goals.strength.kind!=='NONE'&&c0.canonical.schedule?.strengthDays?.length?['STRENGTH']:[])];
  if(rr.mergedAnswers!==undefined){
   if(options[RETENTION_MERGES]!==true)unrec.push('retentionReturn.mergedAnswers');
   else{
    // M1, M2, M4 (SSCTR section 1, strict-subset merges): "no" answers every key it names; "yes" answers only the broad key, never presuming the others.
    const m=isObject(rr.mergedAnswers)?rr.mergedAnswers:{},set=(o,k,v)=>{if(o[k]!==undefined&&o[k]!==v)unrec.push('retentionReturn.mergedAnswers.conflict');else o[k]=v;};
    if(!isObject(rr.mergedAnswers)||Object.keys(m).some(k=>!['painNow','injuryNow','recoveredAndReady'].includes(k))||Object.values(m).some(v=>typeof v!=='boolean'))unrec.push('retentionReturn.mergedAnswers');
    else{
     if(!isObject(el))el={};if(!isObject(readiness.warningSigns))readiness.warningSigns={};if(!isObject(readiness.sports))readiness.sports={};
     if(m.painNow===true)set(el,'pain',true);else if(m.painNow===false){set(el,'pain',false);set(el,'persistentPain',false);set(readiness.warningSigns,'painThatChangesMovement',false);}
     if(m.injuryNow===true)set(el,'injury',true);else if(m.injuryNow===false){set(el,'injury',false);set(readiness.warningSigns,'injuryFromFallOrImpact',false);}
     if(m.recoveredAndReady!==undefined){if(programmed.length!==1)unrec.push('retentionReturn.mergedAnswers.recoveredAndReady');else{set(readiness,'declaredRecovered',m.recoveredAndReady);if(m.recoveredAndReady)readiness.sports[programmed[0]]={...(readiness.sports[programmed[0]]??{}),ready:true};}}
     merged={version:MERGE_VERSION,answers:{...m}};
    }
   }
  }
  const sent=isObject(intake)?{...intake,athlete:{...(intake.athlete??{}),eligibility:el}}:intake,c=merged?canonicalizeIntake(sent):c0;
  // 1-2. Clinical first: the level is the highest of every item answered yes (#124), never lowered by a flag or a pause cause.
  const yes=signsYesIn({warningSigns:readiness.warningSigns,exerciseResponse:r0.exerciseResponse}),flagged=c.status==='CLINICAL_HUMAN_REQUIRED';
  if(yes.length){const g=signRoute(yes);return stopped('CLINICAL_HUMAN_REQUIRED',g.reason,[],{guidance:g.guidance,warningSigns:g.warningSigns});}
  if(flagged)return stopped('CLINICAL_HUMAN_REQUIRED','A current clinical flag or a clinical pause cause routes to qualified human assessment; your onboarding stays on hold, with no plan',[],{guidance:{level:'PROFESSIONAL_ASSESSMENT',wordingStatus:'INTERIM_PENDING_G04'}});
  // 3. Outside the V1 scope, or malformed: answered as a first plan answers it (nothing is planned).
  if(c.status==='UNSUPPORTED')return stopped('UNSUPPORTED','Outside the V1 coaching population or event scope: '+c.scope,[],{scope:c.scope});
  if(c.status==='INVALID_INPUT')return stopped('INVALID_INPUT','Input facts are malformed or contradictory',[],{errors:[...c.errors]});
  // 4. Every item answered, in the form's own vocabulary; the six Cuidados items answered again, each one (unknown is never a no).
  const missing=[...unrec];
  for(const k of READINESS_SIGNS)if(typeof readiness.warningSigns?.[k]!=='boolean')missing.push('retentionReturn.readiness.warningSigns.'+k);
  if(typeof readiness.declaredRecovered!=='boolean')missing.push('retentionReturn.readiness.declaredRecovered');
  const sports=isObject(readiness.sports)?readiness.sports:{};
  for(const k of Object.keys(sports))if(!programmed.includes(k))missing.push(['RUN','STRENGTH'].includes(k)?'retentionReturn.readiness.sports.'+k:'retentionReturn.readiness.sports.unrecognized');
  for(const k of CARE_KEYS)if(typeof el?.[k]!=='boolean')missing.push('athlete.eligibility.'+k);
  missing.push(...(c.missing??[]).filter(x=>!missing.includes(x)));
  for(const s of programmed)if(typeof sports[s]?.ready!=='boolean')missing.push(`retentionReturn.readiness.sports.${s}.ready`);
  if(missing.length)return stopped('ASK','Answer every item of the return form: each warning sign, each of the six health items, that you recovered, and for each sport of your plan whether you are ready to train again',[...new Set(missing)]);
  // 5. Not recovered, or no programmed sport ready: the hold stands, with no question asked again (no ASK loop).
  if(readiness.declaredRecovered!==true||!programmed.some(s=>sports[s].ready===true))return stopped('NOT_READY_TO_RETURN','You told us you are not ready to train again yet: your onboarding stays on hold, with no plan. When you are ready, you can tell us again',[]);
  const read=readReadiness({...readiness,warningSigns:readiness.warningSigns},{programmed});
  if(read.clinical){const g=read.clinical;return stopped('CLINICAL_HUMAN_REQUIRED',g.reason,[],{guidance:g.guidance,warningSigns:g.warningSigns});}
  if(read.ask)return stopped('ASK',read.ask.reason,read.ask.missingInputs.map(x=>'retentionReturn.'+x));
  const value=read.value,day=String(asOf??intake?.asOf??'').slice(0,10);
  if(typeof eventId!=='string'||!eventId)return stopped('HOLD','The return has no event id: nothing is planned',[],{errors:['eventId']});
  const facts={pause:{weeks:0,bySportDays:{RUN:null,STRENGTH:null},readinessDeclared:true},
   restart:{readinessEventId:eventId,strengthRestrictions:clone(value.sports.STRENGTH?.ready?value.sports.STRENGTH.restrictions??[]:[]),notReady:programmed.filter(s=>value.sports[s]?.ready!==true),minimumClass:'MODERATE',fromRetention:true,asOf:day,readBreakIds:[]}};
  return freeze({status:'READY',intake:clone(sent),facts,retentionReturn:{version:RETENTION_RETURN_VERSION,readinessEventId:eventId,readiness:{declaredRecovered:true,sports:clone(value.sports),warningSigns:clone(value.warningSigns)},...(merged?{merged}:{})}});
 }catch(e){return stopped('HOLD','The return facts could not be read: nothing is planned from them',[],{errors:['malformed:'+(e?.constructor?.name??'Error')]});}
}
