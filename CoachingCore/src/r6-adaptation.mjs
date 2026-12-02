import {clone,freeze,hash} from './value.mjs';
import {EVENT_BOUNDARIES,allowsEvent} from './v1-events.mjs';
import {r6Authority,allows,viewOptions} from './r6-authority.mjs';
import {validProgram,programHash,skeletonOf,noviceDensityApplies,firstStrengthBoundary,slotsInUse,advanceRun,advanceStrength,strengthAtBreak,historicalStrength,historicalRun,loggedLoadDecision,adoptionBasis,asEstablishment,heldKnownLoad,resolveExercisePrescription,dayPhaseOf,startStrengthReturn,eventCompletionItem,marathonProjectionItem,validateWeeks,peakOf,contextOf,arrangementCandidates,arrangementDisclosures,strengthTemplates,planPhases,buildGoalModel,blocksFrom,goalDose,runTarget,runMinutesOf,plannedOf,plannedStrengthOf,anchoredStart,projectedStart,WEEK_START,EVENT_PHASES,DEVELOPMENT,BLOCK_INTENT} from './r6-program.mjs';
import {chooseBalanced,interferenceCosts,SEVERITY} from './r6-balanced.mjs';
import {substitutesFor,catalogueEntry,CATALOGUE as CATALOG_CONFIGURATIONS} from './r6-catalogue.mjs';
import {exerciseRow,fitStrengthSession,strengthPrescription,easyPrescription,validateR6Prescription} from './r6-prescription.mjs';
import {withExecutionFacts,aheadOf,usedInWeek,rebasedNext,returnOf,beforeReturn,moveCandidates,choose,counter,rank,fatigueSessions,unavailableSessions,missedMove,conflictSessions,waitSessions,adaptThisWeek,adaptation,withContextChange,composeWeeks,weekAsPlanned,conditionalNext,runGapInForce,aboveFactsCeiling} from './r6-composition.mjs';
import {createLearningModel,updateLearningModel,validateLearningModel,evidenceFor,preferredArrangement,classify} from './r6-learning.mjs';
import {normalizeObservations,utcTimestamp,localDate} from './r6-provenance.mjs';
import {onDate,dayGap,isoDay,LB_TO_KG,toKilograms,RUN_GOALS,STRENGTH_GOALS,EVENTS} from './r6-intake.mjs';
import {screenInterruptionReason,isYes,reasonQuestion} from './r6-clinical.mjs';
import {coachingOf,mergeCoaching,describeCoaching,profileOf,difficultyOf,coachingDisclosures} from './v1-coaching.mjs';
import {readWellbeing,wellbeingFact,readReadiness,readinessFact,isF08Fact,readCheck,checkFact,holdFact,readableF08,unreadableF08,standingHolds,signsYesIn,signRoute,signsFor,exerciseSignsFor,WARNING_SIGNS,ILLNESS_TYPE,WELLBEING_DECLARED,READINESS_DECLARED,WELLBEING_CHECKED,CLINICAL_HOLD,READINESS_SIGNS,EXERCISE_SIGNS,WINDOW_DAYS,SYSTEMIC_CONDITIONS} from './v1-f08.mjs';
import {repertoireAuthority,repertoireBinding,allowsCandidate,NO_KG_CONVENTIONS,incrementFor,kgText,configurationOf,ladderNext,ladderPrevious,ladderChangesSubpattern,admitted,skillRank,RUN_CLASS_THRESHOLDS,ROTATION_DEFERRED_PHASES} from './r7b-repertoire.mjs';

export const REVIEW_VERSION='R6-REVIEW-1';
const KIND_ALIASES={REVIEW:'WEEKLY_REVIEW',MISSED_ESSENTIAL:'MISSED_SESSION',MISSED_OPTIONAL:'MISSED_SESSION',RETURN:'RETURN_AFTER_PAUSE',CONFLICT:'DOUBLE_CONFLICT',DOUBLE_INFEASIBLE:'DOUBLE_CONFLICT',EVENT_NEAR:'EVENT_WEEK_CONFLICT',SESSION_MOVED:'UNAVAILABLE_DAY',TRAVEL:'EQUIPMENT_CHANGE',SUBSTITUTION_NEED:'EQUIPMENT_CHANGE'};
export const REVIEW_KINDS=['WEEKLY_REVIEW','MISSED_SESSION','PARTIAL_SESSION','UNDERPERFORMANCE','OVERPERFORMANCE','PROGRESSION_NOT_TOLERATED','PROGRESSION_TOO_EASY','LOCAL_FATIGUE','SYSTEMIC_FATIGUE','SCHEDULE_CHANGE','UNAVAILABLE_DAY','DOUBLE_CONFLICT','EQUIPMENT_CHANGE','GOAL_CHANGE','EVENT_DATE_CHANGE','RETURN_AFTER_PAUSE','EVENT_WEEK_CONFLICT','RECOVERED','EXERCISE_SUBSTITUTION','PREFERENCE_CHANGE','NOT_FEELING_100','READINESS_DECLARATION','WELLBEING_CHECK'];
const HORIZONS=['H0_SESSION','H1_WEEK','H2_BLOCK','H3_GOAL_EVENT'];
const CLINICAL_KEYS=['pain','persistentPain','injury','illness','functionalLimitation','clinicalConcern'];
export const sessionType=s=>s.sport==='RUN'?'RUN:'+s.role:'STRENGTH:'+(s.templateType??s.prescription?.family??'SESSION');
const RUN_GATE_ROLE={LONG:'LONG',QUALITY:'QUALITY',EASY:'EASY',WALK_JOG:'WALK_JOG'};
/** Gate precedence (decision authority closure, QE-R7ASC-03): a gate that stops progression outranks one that allows it. */
const GATE_ORDER={EARNED:0,ADVANCE:1,HOLD:2,REGRESS:3};
/** The reactive signals a pending unreported-training question carries to its answer (R7-C SSCTR-SD-03), with the words that name them. */
const REACTIVE={SYSTEMIC_FATIGUE:'systemic fatigue',LOCAL_FATIGUE:'local fatigue',UNDERPERFORMANCE:'underperformance',PROGRESSION_NOT_TOLERATED:'progression not tolerated',OVERPERFORMANCE:'overperformance',PROGRESSION_TOO_EASY:'progression too easy'};

// ---------- reference continuation state ----------
function previousValidity(program,review,{readiness=false}={}){
 const st=review.referenceState;if(!st)return null;
 const {hash:digest,...body}=st;
 if(st.version!=='R6-REFERENCE-STATE-1'||st.athleteId!==program.athleteId||digest!==hash(body)||Date.parse(st.asOf)>Date.parse(utcTimestamp(review.asOf)??0))return {status:'HOLD',reason:'Reference state integrity, ownership or clock is invalid'};
 if(!st.pending)return null;
 // V1CP F08 (DR-148): the athlete's readiness declaration is the act that answers a clinical continuation; its handler binds it or keeps the hold.
 if(st.pending.status==='CLINICAL_HUMAN_REQUIRED'&&readiness)return null;
 if(st.pending.status==='CLINICAL_HUMAN_REQUIRED')return {status:'CLINICAL_HUMAN_REQUIRED',reason:'A prior clinical dependency remains outside this nonclinical reference; no automatic clearance'};
 const kind=KIND_ALIASES[review.event?.kind]??review.event?.kind;
 if(kind==='RECOVERED')return {status:'ASK',reason:'A generic recovered label does not supply the specific facts the pending decision needs',missingInputs:st.pending.missingInputs??[]};
 return null;
}
/** V1CP (SEC-V1CPI-03, QRE-V1CP-03): a clinical hold a decision opens joins the record as a CLINICAL_HOLD fact; a hold the record already holds
 * (standing) adds none, and a replay adds none. V1CP Fix-Forward SB-4 (SEC-V1CPR-02): standing is read from the record only, from this athlete's
 * readable rows: a hold row of another athlete, an altered row, a hold released by a later readiness declaration or a stale clinical reference
 * never suppresses the fact of a hold this decision opens. */
function withHoldFact(program,review,result){
 if(result.status!=='CLINICAL_HUMAN_REQUIRED')return result;
 const asOf=utcTimestamp(review?.asOf),id=review?.event?.id;if(!asOf||typeof id!=='string'||!id.trim()||!program?.athleteId)return result;
 const ledger=Array.isArray(result.actualLedger)?result.actualLedger:Array.isArray(review?.actualLedger)?clone(review.actualLedger):review?.actualLedger==null?[]:null;
 if(!ledger)return result;
 const f08=readableF08(ledger.filter(isF08Fact),{athleteId:program.athleteId,at:Date.parse(asOf)});
 if(standingHolds(f08).holds.length)return result;
 return {...result,actualLedger:[...ledger,holdFact(program,id,asOf)]};
}
/** V1 Coaching Integration Boundary CF-OBS-1 (PCG-V1CPFF-CFOBS1-r1 Q1-Q4; Security C2; QRE): the record is the source of truth of a clinical hold, the
 * reference state only a cache that can add protection. A hold this athlete's readable record holds (standingHolds) keeps every review kind but the
 * readiness declaration on the clinical route, with no prescription, whatever reference state is sent with it: absent, stale, re-sealed clean or
 * altered. The declaration is decided by its own handler, which binds it to the holds on record (the release path). */
function recordHoldGuard(program,review,{readiness=false}={}){
 if(readiness)return null;
 const asOf=utcTimestamp(review?.asOf),rows=Array.isArray(review?.actualLedger)?review.actualLedger.filter(isF08Fact):[];
 if(!asOf||!rows.length)return null;
 return standingHolds(readableF08(rows,{athleteId:program.athleteId,at:Date.parse(asOf)})).holds.length?{status:'CLINICAL_HUMAN_REQUIRED',reason:'A clinical hold is on your record: no training is planned until you tell us, sport by sport, that you are ready to train again (readiness declaration); your record keeps being kept'}:null;
}
function withReference(program,review,result){
 const prior=review?.referenceState,{hash:digest,...priorBody}=prior??{},priorValid=!!prior&&prior.athleteId===program?.athleteId&&digest===hash(priorBody);
 const clinicalSticky=priorValid&&prior.pending?.status==='CLINICAL_HUMAN_REQUIRED'&&!result.readinessRestart;
 if(clinicalSticky&&result.status!=='CLINICAL_HUMAN_REQUIRED')result={...result,status:'CLINICAL_HUMAN_REQUIRED',action:'CLINICAL_HUMAN_REQUIRED',proposal:null,reason:'Prior clinical dependency is preserved; this reference cannot clear it'};
 const pendingStatus=['ASK','HOLD','UNSUPPORTED','CLINICAL_HUMAN_REQUIRED'].includes(result.status);
 // R7-C P3-02: a change made while a question about the plan stays open (heldByRunGap) carries that question, still pending: the plan in force is
 // not valid until it is answered.
 const carried=!pendingStatus&&!!result.question;
 const pending=clinicalSticky?clone(prior.pending):pendingStatus||carried?{status:carried?'ASK':result.status,reason:result.reason,missingInputs:clone(result.missingInputs??[]),eventKind:KIND_ALIASES[review?.event?.kind]??review?.event?.kind??null,eventId:review?.event?.id??null}:null;
 // R7-C SSCTR-SD-03: a reactive signal (a fatigue or performance report) that the unreported-training question held, with nothing applied or
 // recorded (an ASK with no proposal, heldByRunGap), travels with the pending question through its own week, so the answer re-evaluates it
 // (evaluateProgram) instead of losing it; while the decision stays pending in that week it keeps travelling. A week's signal acts on that
 // week only, and a clinical route takes over from it. A change kept beside the still-open question keeps it travelling too (QE-R7C-03).
 if(pending&&(pendingStatus||carried)&&!clinicalSticky&&result.status!=='CLINICAL_HUMAN_REQUIRED'){
  const target=review?.targetSessionId??review?.event?.sessionId;
  const own=result.status==='ASK'&&result.question?.kind==='UNREPORTED_TRAINING'&&!result.proposal&&Object.hasOwn(REACTIVE,pending.eventKind??'')?{kind:pending.eventKind,eventId:review.event.id,asOf:utcTimestamp(review.asOf),weekIndex:review.weekIndex,...(review.signals&&typeof review.signals==='object'?{signals:clone(review.signals)}:{}),...(target!==undefined?{targetSessionId:clone(target)}:{})}:null;
  const signal=own??(priorValid&&prior.pending?.signal&&prior.pending.signal.weekIndex===review?.weekIndex?clone(prior.pending.signal):null);
  if(signal)pending.signal=signal;
 }
 const asOf=utcTimestamp(review?.asOf)&&(!priorValid||Date.parse(review.asOf)>=Date.parse(prior.asOf))?utcTimestamp(review.asOf):priorValid?prior.asOf:null;
 const body={version:'R6-REFERENCE-STATE-1',athleteId:program?.athleteId??null,programHash:result.proposal?.hash??program?.hash??null,asOf,pending,scope:'Synthetic reference continuation state; never authorizes official plan effects'};
 return {...result,planValidity:{status:pending?'REQUIRES_RECONCILIATION':'VALID_WITHIN_CURRENT_BOUNDED_SCOPE'},referenceState:{...body,hash:hash(body)}};
}
// ---------- binding and evidence ----------
function interferenceBefore(program,s,hybrid){
 const w=program.weeks[s.weekIndex],prev=program.weeks[s.weekIndex-1],sessions=[...(prev?prev.sessions.map(x=>({...x,day:x.day-7})):[]),...w.sessions].filter(x=>x.prescription);
 return interferenceCosts(sessions,{wrap:false,hybrid}).filter(c=>c.afterId===s.id).map(c=>c.cause);
}
/** Logged sets per planned exercise. Loads are read in kilograms in the planned convention; a set in another unit or
 * convention leaves the load unknown and asked about, never adopted (QRE-R6-01). */
function strengthLogs(o,s){
 const out={};
 for(const e of Array.isArray(o.actual?.exercises)?o.actual.exercises:[]){
  if(!e||typeof e!=='object')continue;
  const planned=s.prescription.exercises.find(x=>x.id===e.id),sets=Array.isArray(e.sets)?e.sets.filter(x=>x&&typeof x==='object'):[];
  if(!planned||!sets.length)continue;
  const conv=planned.load.convention,raw=NO_KG_CONVENTIONS.includes(conv)?[]:sets.map(x=>typeof x.load==='number'?x.load:x.load?.value).filter(Number.isFinite);
  // Unit and convention decide whether a value can be read; its size is judged later (an implausible value is asked, not unknown).
  // Bodyweight, band and assistance rows carry no kilogram: a logged band or assistance value is never read as a load (B0-C04).
  const read=x=>{const l=x.load;if(l===undefined||l===null||NO_KG_CONVENTIONS.includes(conv))return {kg:null,unknown:false};if(typeof l==='number')return Number.isFinite(l)?{kg:l,unknown:false}:{kg:null,unknown:true};
   const c=l.convention??conv,u=typeof l.unit==='string'?l.unit.trim().toUpperCase():null;if(c!==conv||!Number.isFinite(l.value))return {kg:null,unknown:true};
   return u==='KG'?{kg:l.value,unknown:false}:u==='LB'?{kg:Math.round(l.value*LB_TO_KG*2)/2,unknown:false}:{kg:null,unknown:true};};
  const readings=sets.map(read),unitUnknown=readings.some(r=>r.unknown);
  // A set without a repetition count is unknown, not zero repetitions: the target is then neither met nor missed (R7-A; gates.missingLogs).
  const loads=unitUnknown?[]:readings.map(r=>r.kg).filter(Number.isFinite),rirs=sets.map(x=>x.rir).filter(Number.isFinite),reps=sets.map(x=>x.reps).filter(x=>Number.isFinite(x)&&x>=0),repsKnown=reps.length===sets.length;
  const shortfall=sets.length<planned.sets||reps.some(x=>x<planned.reps);
  out[e.id]={load:loads.length?Math.max(...loads):null,loggedRaw:raw.length?Math.max(...raw):null,unitUnknown,convention:conv,reps:repsKnown?Math.min(...reps):null,setsDone:sets.length,plannedSets:planned.sets,plannedReps:planned.reps,plannedRir:planned.rir,minRir:rirs.length?Math.min(...rirs):null,repsMet:shortfall?false:repsKnown?true:null};
 }
 return out;
}
/** Athlete confirmations of a logged load (SSCTR D45): {exerciseId, value, unit KG or LB, convention}. Anything else confirms nothing. */
function loadConfirmationsOf(list){
 const out={};
 for(const c of Array.isArray(list)?list:[]){
  if(!c||typeof c!=='object'||typeof c.exerciseId!=='string')continue;
  const kg=toKilograms({value:c.value,unit:c.unit,convention:c.convention});
  if(kg?.unit==='KG')out[c.exerciseId]={kg:kg.value,convention:kg.convention};
 }
 return out;
}
const confirmationFor=(confirmations,id,l)=>{const c=confirmations?.[id];return c&&c.convention===l.convention?c:null;};
const WHY_NOT_USED={MACHINE_SETTING_UNCONFIRMED:'a heavier machine setting becomes your reference once you confirm it or log the same setting again (R7-D F03-B)',LOGGED_LOAD_ABOVE_PLAN_TARGET_NOT_MET:'it is above the plan and the target reps or reps in reserve were not met, so the planned load stays',ESTABLISHMENT_LOG_UNCONFIRMED:'a first logged load becomes your reference only once you confirm it or log it again'};
/**
 * Logged loads that were not adopted as the next reference are asked about (QRE-R6-02; SSCTR D44, D45). Built after the
 * decision: with gates, each question follows the transition's own adoption rule; before the week is gated the target
 * criterion is not judged. A confirmed value is reported as confirmed, never asked again. Every logged value is checked; only
 * the deciding log of an exercise (the week's last usable one) can leave it waiting for confirmation.
 */
function loggedLoadQuestions(program,sk,w,ev,{gates=null,confirmations={},base=null}={}){
 // The week's start as the decision read it (PlanningView, state model), so a question follows the adoption the transition made.
 const used=usedInWeek(program.weeks[w]),state=(base??program.stateTrace[w])?.strength?.exercises??{},out=[],G=gates?{ALL:'HOLD',...gates}:null,deciding=loggedLoads(ev,confirmations);
 for(const row of ev.rows)for(const [id,l] of Object.entries(row.logs??{})){
  const c=confirmationFor(confirmations,id,l);
  if(l.unitUnknown&&!c){out.push({exerciseId:id,sessionId:row.sessionId,logged:l.loggedRaw,reason:'LOGGED_UNIT_OR_CONVENTION_UNKNOWN',question:`Confirm the load logged for ${id}: its unit or convention is not the planned one, so it was not used`});continue;}
  // The question judges a log against the exposure it was logged in, as the transition does (SSCTR D44; R7-A); an exercise the start does not hold
  // with a known load is an establishment, whatever its row prescribed (asEstablishment, heldKnownLoad; QE-R7ASM-01, QE-R7ASC-01).
  const row0=used.find(x=>x.id===id&&x.session===row.sessionId)??used.find(x=>x.id===id),u=heldKnownLoad(state[id])?row0:asEstablishment(row0),load=c?c.kg:l.load;if(!u||!Number.isFinite(load))continue;
  const k=G?G[id]??G.STRENGTH??G.ALL:null,own=deciding[id]?.sessionId===row.sessionId;
  const d=loggedLoadDecision(sk.op.strength,adoptionBasis(state[id],u),u,{load,convention:l.convention,confirmed:!!c,earlier:own?deciding[id].earlier:null},{advanced:k?['ADVANCE','EARNED'].includes(k):null,hint:sk.cap?.strength?.loadHints?.[id]??null});
  if(d.adopted&&!d.capped||d.pending&&!own)continue;
  const kg=kgText(load,l.convention);
  out.push({exerciseId:id,sessionId:row.sessionId,logged:load,planned:d.planned??null,reason:d.reason,...(c?{confirmed:true}:{}),question:`${c?'The confirmed':'Confirm the'} ${kg} ${c?'for':'logged for'} ${id}${d.planned!=null?` (planned ${d.planned} kg)`:''}: ${d.capped?'the next load stays at the earlier ceiling':WHY_NOT_USED[d.reason]??'it was not used to set the next load'}`});
 }
 return out;
}
/** A future known load that differs from the plan is a modification, not an instantiation of a placeholder. */
const knownLoadsChanged=(a,b,from)=>{const old=new Map(a.weeks.filter(w=>w.index>=from).flatMap(w=>w.sessions.filter(s=>s.prescription?.exercises).flatMap(s=>s.prescription.exercises.filter(e=>e.load.mode==='KNOWN').map(e=>[s.id+':'+e.id,e.load.value]))));return b.weeks.filter(w=>w.index>=from).some(w=>w.sessions.some(s=>(s.prescription?.exercises??[]).some(e=>e.load.mode==='KNOWN'&&old.has(s.id+':'+e.id)&&old.get(s.id+':'+e.id)!==e.load.value)));};
/** A future run prescription that differs from the plan (R7-C G01): runs have no placeholders, so any difference is a modification. */
const runsChanged=(a,b,from)=>{const old=new Map(a.weeks.filter(w=>w.index>=from).flatMap(w=>w.sessions.filter(s=>s.sport==='RUN').map(s=>[s.id,hash(s.prescription??null)])));return b.weeks.filter(w=>w.index>=from).some(w=>w.sessions.some(s=>s.sport==='RUN'&&old.has(s.id)&&old.get(s.id)!==hash(s.prescription??null)));};
/**
 * The reason of a C15 re-base (R7-C P3-03): only facts that hold, read from the structures that carry them, never a cause inferred from the
 * difference itself.
 * - What differs: next week's run sessions as the executed record plans them against the plan's earlier ones, each with its minutes.
 * - The weeks that plan had assumed executed: from the latest week whose run start is evidence-anchored (startAuthority: intake, a review's
 *   evidence or a return's entry; the starts after it are CONDITIONAL_PLAN projections) to this week.
 * - In those weeks, the run sessions with no report at all outside a declared interruption: named only when there are some.
 * - A declared interruption whose days fall in those weeks or whose return set one of their starts: named with its dates.
 * With neither, the reason says only that next week follows the executed record, not the plan's earlier projection.
 */
function rebaseReason(ctx,projected){
 const {program,w}=ctx,label=s=>s.role==='LONG'?'long run':s.role.toLowerCase().replace(/_/g,' ');
 const before=new Map((program.weeks[w+1]?.sessions??[]).filter(s=>s.sport==='RUN').map(s=>[s.id,s]));
 const minutes=x=>x.prescription&&x.status!=='SKIPPED'?`${label(x)} ${x.prescription.durationMinutes} min`:'no run';
 const diffs=(projected.weeks[w+1]?.sessions??[]).filter(s=>s.sport==='RUN'&&before.has(s.id)&&minutes(s)!==minutes(before.get(s.id))).map(s=>`${minutes(s)}, planned ${minutes(before.get(s.id))}`);
 let j=w;while(j>0&&program.weeks[j].startAuthority?.RUN?.provenance===WEEK_START.CONDITIONAL_PLAN)j--;
 const from=program.weeks[j].startDate,until=program.weeks[w].startDate,reported=new Set((ctx.fullLedger??ctx.ledger).map(o=>o.sessionId));
 const reports=program.decisions.filter(d=>d.action==='REESTABLISH'),gone=new Set(reports.map(d=>d.interruption?.supersedes).filter(Boolean));
 const breaks=reports.filter(d=>!gone.has(d.eventId)).map(d=>breakOf(program,d)).filter(b=>b.end>=from&&b.start<onDate(until,7)||Number.isInteger(b.fromWeek)&&b.fromWeek>=j&&b.fromWeek<=w);
 const unreported=program.weeks.slice(j,w).flatMap(x=>x.sessions).filter(s=>s.sport==='RUN'&&s.prescription&&s.status!=='SKIPPED'&&!reported.has(s.id)&&!breaks.some(b=>s.date>=b.start&&s.date<=b.end)).sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0);
 const n=unreported.length;
 const facts=[
  ...(n?[`the plan had assumed every session from ${from} executed, and ${n} run session${n>1?'s':''} (${unreported[0].date}${n>1?' to '+unreported.at(-1).date:''}) ha${n>1?'ve':'s'} no report: unreported training earns nothing`]:[]),
  ...breaks.map(b=>`a break was declared from ${b.start} to ${b.end}, and next week follows what was executed since its return`)];
 return `Executed as planned this week; next week’s runs follow the executed record, not the plan’s earlier projection${diffs.length?' ('+diffs.join('; ')+')':''}${facts.length?'; '+facts.join('; '):''}; so the plan is re-based, not kept`;
}
/** Comparable phase class of a week; return and restart periods form their own class. */
export function phaseClassOf(policy,phase,mode){
 if(['RETURN','RESTART'].includes(mode))return 'RETURN';
 for(const [cls,list] of Object.entries(policy.operational.learning.comparablePhaseClasses))if(list.includes(phase))return cls;
 return phase;
}
/** Dose key: family plus ladder and step for quality, family for other runs, the planned prescription for strength. */
export const doseKeyOf=s=>!s?.prescription?null:s.sport==='RUN'?(s.role==='QUALITY'?`${s.prescription.family}:${s.progression?.ladder??'-'}:${s.progression?.value??'-'}`:s.prescription.family):s.plannedPrescriptionHash??null;
const modeOf=(program,s)=>s.sport==='RUN'?program.stateTrace[s.weekIndex]?.run?.mode??'EASY':program.stateTrace[s.weekIndex]?.strength?.returnEntry===true||Object.values(program.stateTrace[s.weekIndex]?.strength?.exercises??{}).some(e=>Number.isInteger(e.returnStep))?'RETURN':'NORMAL';
/**
 * V1RWS (Run Workout Structure, Founder decision of 2026-11-13): the one amendment of this file after COACHINGCORE-V1-FREEZE-1. The key, internal
 * and never serialized, under which the native run format entry point (v1-run-format-index.mjs) hands its completion reader to every binding of a
 * record (the review, the record kept under a clinical hold, viewMovedBy, gapAnsweredBy and historicalStateOf). Without it every binding reads
 * exactly as before. With it, a run report the reader classifies (DISTANCE, PARTIAL, STOPPED, UNKNOWN) is complete only as DISTANCE, and only
 * when the report itself says completed: a native distance target is met by its distance, never by the minutes it took. The reader is called on the canonical row (duplicates already merged), so
 * no reading a client sends is ever read; a report it does not classify, and every strength report, keeps the minutes read below. A reader that
 * fails classifies nothing as complete. An integration passes no options (QRE-V1FC-05).
 */
export const READS_COMPLETION=Symbol('V1RWS: the completion reader of the native run format entry point');
const READ_STATUSES=new Set(['DISTANCE','PARTIAL','STOPPED','UNKNOWN']);
const completionRead=(reads,o,s)=>{if(typeof reads!=='function'||s.sport!=='RUN')return null;let r;try{r=reads(o,s);}catch{return 'UNKNOWN';}return READ_STATUSES.has(r)?r:null;};
function bindObservations(program,accepted,hybrid,policy,reads=null){
 const sessions=new Map(program.weeks.flatMap(w=>w.sessions.map(s=>[s.id,{s,w}]))),bound=[],unbound=[];
 // V1 Core Safety & Lifecycle (QRE-AIF-02, L-APP-06): in a plan made from the record, a row bound under an earlier plan (bound to a session id
 // outside this plan's namespace) is that plan's history. It is carried exactly as recorded and never re-bound to a session of this plan. A plan
 // without a namespace binds as before.
 const ns=typeof program.sessionNamespace==='string'?program.sessionNamespace+'.':null;
 for(const o of accepted){
  const x=sessions.get(o.sessionId);
  if(ns&&!x&&typeof o.sessionId==='string'&&!o.sessionId.startsWith(ns)&&o.context?.sessionId===o.sessionId){unbound.push(o);continue;}
  if(!x||!x.s.prescription){unbound.push({...o,context:{sessionType:x?'REST_BY_DESIGN':'UNPLANNED'},comparable:false});continue;}
  // A race's duration is the event window (operational.event.raceDay), not a target: a finished race is complete however fast (R7-A).
 const {s,w}=x,p=s.prescription,minutesOk=s.sport==='STRENGTH'||s.role==='RACE'||!Number.isFinite(o.actual.minutes)||o.actual.minutes>=0.9*p.durationMinutes;
  const logs=s.sport==='STRENGTH'?strengthLogs(o,s):{},setsOk=s.sport!=='STRENGTH'||!Object.keys(logs).length||Object.values(logs).every(l=>l.setsDone>=l.plannedSets);
  const read=completionRead(reads,o,s),complete=o.actual.completed===true&&(read?read==='DISTANCE':minutesOk&&setsOk);
  bound.push({...o,partial:!complete,comparable:o.comparable!==false&&complete&&o.confounded!==true,confounded:o.confounded===true,logs,context:{sessionId:s.id,sessionType:sessionType(s),sport:s.sport,role:s.role,family:p.family,doseKey:doseKeyOf(s),runMinutes:runMinutesOf(s)||null,mode:modeOf(program,s),phaseClass:phaseClassOf(policy,w.phase,modeOf(program,s)),weekIndex:w.index,phase:w.phase,arrangementId:w.arrangementId,plannedHash:s.plannedPrescriptionHash,plannedMinutes:p.durationMinutes,dateShift:dayGap(s.date,o.localDate),interferenceBefore:interferenceBefore(program,s,hybrid)}});
 }
 return {bound,unbound};
}
/** R7-D F04: a confounded execution (heat or terrain, for example) cannot be read for performance or effort, so they neither earn nor count
 * against it; an adverse recovery or an impaired next day reported with it is independent of that reading and stays adverse evidence. */
const adverseBeyondConfounding=o=>o.response?.recovery==='ADVERSE'||o.response?.nextDayFunction==='IMPAIRED';
/** V1 blocker closure (C-O1-3, SSCTR_O1_R1 decision A): on a flagged row (an execution in dispute) the response shown is the first-admitted
 * report's, so who spoke first decided whether an adverse recovery or an impaired next day reached the protective readers. Every voice the row
 * keeps (its own and `provenance.parts`) is heard: when any of them states one, the row reads ADVERSE, in every order of arrival and after any
 * correction that does not resolve the dispute. A flagged row is never credit, progression or calibration, so this only ever protects. */
const voicedAdverse=o=>o?.conflicted===true&&[o.response,...Object.values(o.provenance?.parts&&typeof o.provenance.parts==='object'?o.provenance.parts:{}).map(p=>p?.response)].some(r=>!!r&&typeof r==='object'&&(r.recovery==='ADVERSE'||r.nextDayFunction==='IMPAIRED'));
const kindOf=o=>voicedAdverse(o)?'ADVERSE':o.partial?'PARTIAL':o.confounded?(adverseBeyondConfounding(o)?'ADVERSE':'CONFOUNDED'):classify(o);
/** A report that the session was not done at all (R7-C G01, record fidelity, CQ-R6-19/H17): not completed, no minutes and no logged set. */
const notDone=o=>o.actual?.completed===false&&!(Number(o.actual?.minutes)>0)&&!(Array.isArray(o.actual?.exercises)&&o.actual.exercises.some(e=>Array.isArray(e?.sets)&&e.sets.length));
function weekEvidence(program,w,asOfLocal,ledger,quarantined){
 const week=program.weeks[w];
 // A session the plan moved to another day lives on in the session it moved to (movedTo): unless it was itself reported executed (or a report of
 // it is in conflict), it is no unreported or missed row of its role, so an executed moved session is gated on its own report (R7-C G01, record
 // fidelity, CQ-R6-19/H22); a report that it was not done only confirms the move. A session skipped without a move keeps its row: the next
 // comparable session repeats the last executed dose (R6).
 const rows=(week?.sessions??[]).filter(s=>s.prescription&&!(s.status==='SKIPPED'&&s.movedTo&&!ledger.some(o=>o.sessionId===s.id&&!notDone(o))&&!quarantined.includes('session:'+s.id))).map(s=>{
  const obs=ledger.filter(o=>o.sessionId===s.id),latest=obs.at(-1)??null,conflicted=quarantined.includes('session:'+s.id);
  // A report that the session was not done is a known miss, never a partial execution; it still holds the dose and earns nothing.
  const status=conflicted?'CONFLICTED':latest?(notDone(latest)?'MISSED':latest.partial?'PARTIAL':'COMPLETED'):s.date<asOfLocal?'MISSED':s.date===asOfLocal?'NOT_REPORTED':'PENDING';
  return {sessionId:s.id,sport:s.sport,role:s.role,key:s.key,optional:s.optional,date:s.date,status,kind:latest?kindOf(latest):null,eventId:latest?.eventId??null,logs:latest?.logs??{},exercises:s.sport==='STRENGTH'?s.prescription.exercises.map(e=>e.id):[]};
 });
 const adverse=rows.filter(r=>r.kind==='ADVERSE');
 return {week:w,rows,completed:rows.filter(r=>r.status==='COMPLETED').length,missed:rows.filter(r=>['MISSED','NOT_REPORTED'].includes(r.status)).length,partial:rows.filter(r=>r.status==='PARTIAL').length,pending:rows.filter(r=>r.status==='PENDING').length,conflicted:rows.filter(r=>r.status==='CONFLICTED').length,adverseSessions:adverse.length,systemicConvergence:new Set(adverse.map(r=>r.sport)).size>1||adverse.length>=3};
}
/** Ledger-based recent counts (operational completed-work record; learning consent governs only the athlete model). */
function recent(ledger,type,asOf,days,{since=null,pool=null,surplusOutsideConsolidation=false}={}){
 const rows=ledger.filter(o=>o.context?.sessionType===type&&(!pool||o.context.phaseClass===pool)&&Date.parse(asOf)-Date.parse(o.observedAt)<=days*86400000&&Date.parse(o.observedAt)<=Date.parse(asOf)&&(!since||Date.parse(o.observedAt)>Date.parse(since)));
 const kinds=rows.map(kindOf),surplusRows=rows.filter((o,i)=>kinds[i]==='SURPLUS'&&!(surplusOutsideConsolidation&&o.context.phase==='CONSOLIDATION')),surplusTimes=surplusRows.map(o=>Date.parse(o.observedAt));
 return {adverse:kinds.filter(k=>k==='ADVERSE').length,surplus:surplusRows.length,compatible:kinds.filter(k=>k==='COMPATIBLE').length,conflicting:kinds.filter(k=>k==='CONFLICTING').length,span:surplusTimes.length?(Math.max(...surplusTimes)-Math.min(...surplusTimes))/86400000:0};
}
const lastRegression=(program,key)=>program.decisions.filter(d=>d.gates?.[key]==='REGRESS').map(d=>d.asOf).sort().at(-1)??null;
const lastReturn=program=>program.decisions.filter(d=>d.action==='REESTABLISH').map(d=>d.asOf).sort().at(-1)??null;
const later=(a,b)=>!a?b:!b?a:Date.parse(a)>=Date.parse(b)?a:b;
/**
 * Gates for the transition after week w: per run role and per strength exercise. EARNED is one step and is unavailable in
 * walk/jog, restart and return; surplus counts only comparable observations of the same phase class since the last return,
 * outside consolidation weeks. A strength step needs a logged set meeting the target with reserve at or above the
 * prescribed RIR minus one; without a log the dose holds.
 */
function weeklyGates(program,sk,w,ev,ledger,asOf,{systemic=false,base=null}={}){
 // V1CP (SSCTR-V1CP Q09, Q11): the coach profile and the strength difficulty act here only as holds (C-Q09-1).
 const conservative=profileOf(sk.c)==='CONSERVATIVE',lowerStrength=difficultyOf(sk.c,'STRENGTH')==='LOWER';
 const L=sk.op.learning,SG=sk.op.strength.gates,gates={},reasons=[],phase=sk.plan.phases[w],nearEvent=['SPECIFIC','TAPER','RACE_WEEK','POST_EVENT'].includes(sk.plan.phases[w+1])||['TAPER','RACE_WEEK','POST_EVENT'].includes(phase);
 // One verdict per gate key, whatever order its roles or rows are read in (decision authority closure, QE-R7ASC-03): the most restrictive one
 // stands, so a role or row that holds or steps back a dose is never overwritten by one read after it. In RETURN and RESTART every run role gates
 // on EASY (SSCTR R13): a missed long run holds the return, and a run not yet due (PENDING) holds it until it is executed.
 const setGate=(key,value,why)=>{if(!(key in gates)||GATE_ORDER[value]>GATE_ORDER[gates[key]])gates[key]=value;reasons.push({key,gate:value,why});};
 // The week's start the gates read for its mode and return steps (state model): the caller's base, a PlanningView start or the evidence state;
 // the stored start only when none is given.
 const start=base??program.stateTrace[w];
 const runState=start?.run,mode=runState?.mode??'EASY',noEarned=['WALK_JOG','RESTART','RETURN'].includes(mode),returnStart=lastReturn(program);
 const runPool=phaseClassOf(sk.authority.policy,phase,mode);
 for(const [role,key] of Object.entries(RUN_GATE_ROLE)){
  const rows=ev.rows.filter(r=>r.sport==='RUN'&&r.role===role);if(!rows.length)continue;
  const gateKey=mode==='RESTART'||mode==='RETURN'?'EASY':key;
  const type='RUN:'+role,r=recent(ledger,type,asOf,L.repeatedAdverseWindowDays,{since:later(lastRegression(program,gateKey),returnStart),pool:runPool}),s21=recent(ledger,type,asOf,21,{since:returnStart,pool:runPool,surplusOutsideConsolidation:true});
  if(rows.some(x=>['MISSED','NOT_REPORTED','PARTIAL','CONFLICTED','PENDING'].includes(x.status))){setGate(gateKey,'HOLD',`${role}: not executed as planned this week (${rows.map(x=>x.status).join(',')}); repeat the dose, no debt`);continue;}
  if(r.adverse>=L.repeatedAdverseForRegression){setGate(gateKey,'REGRESS',`${role}: ${r.adverse} comparable adverse responses within ${L.repeatedAdverseWindowDays} days`);continue;}
  if(rows.some(x=>x.kind==='ADVERSE'||x.kind==='CONFLICTING')){setGate(gateKey,'HOLD',`${role}: one adverse or conflicting response is a signal, not a trend; repeat the dose`);continue;}
  // V1CP P2 (SSCTR-V1CP Q09): the conservative coach holds an EASY-mode development step after a completed run with no reported response (never REGRESS,
  // never adverse: unknown is not adverse); WALK_JOG, RESTART and RETURN keep their recipes.
  if(conservative&&mode==='EASY'&&DEVELOPMENT.includes(phase)&&rows.some(x=>x.kind==='COMPLETED_NO_RESPONSE')){setGate(gateKey,'HOLD',`${role}: completed with no reported effort and recovery; the conservative coach waits for them before a step`);continue;}
  if(!noEarned&&s21.surplus>=L.earnedProgressionSessions&&s21.span>=7&&!s21.adverse&&!s21.conflicting&&DEVELOPMENT.includes(phase)&&!nearEvent){setGate(gateKey,'EARNED',`${role}: ${s21.surplus} comparable easier-than-target executions over ${Math.round(s21.span)} days; one extra step`);continue;}
  setGate(gateKey,'ADVANCE',`${role}: executed without adverse signal`);
 }
 // Repetitions not logged are unknown (repsMet null): neither a met nor a missed target (R7-A; gates.missingLogs "HOLD without regression").
 const below=l=>l.repsMet===false||Number.isFinite(l.minRir)&&Number.isFinite(l.plannedRir)&&l.minRir<l.plannedRir-SG.advanceMinimumLoggedRirBelowPrescribed;
 const surplus=l=>l.repsMet===true&&Number.isFinite(l.minRir)&&Number.isFinite(l.plannedRir)&&l.minRir>=l.plannedRir+SG.earnedLoggedRirAbovePrescribed;
 for(const row of ev.rows.filter(x=>x.sport==='STRENGTH'))for(const id of row.exercises){
  const exState=start?.strength?.exercises?.[id],returning=Number.isInteger(exState?.returnStep);
  // The logs a gate counts exist by its clock (state model consumer closure, Property D): when the evidence reducer reads an earlier week at that
  // week's own clock, a log executed after it never makes that week REGRESS or EARNED, as recent() already bounds the adverse count.
  const since=later(lastRegression(program,id),returnStart),type='STRENGTH:'+row.role.replace('STRENGTH_',''),log=row.logs[id],hist=ledger.filter(o=>o.logs?.[id]&&Date.parse(asOf)-Date.parse(o.observedAt)<=L.repeatedAdverseWindowDays*86400000&&Date.parse(o.observedAt)<=Date.parse(asOf)&&(!since||Date.parse(o.observedAt)>Date.parse(since)));
  const missedReps=hist.filter(o=>below(o.logs[id])).length,easy=hist.filter(o=>surplus(o.logs[id])&&o.context?.phase!=='CONSOLIDATION').length,adverse=recent(ledger,type,asOf,L.repeatedAdverseWindowDays,{since}).adverse;
  if(['MISSED','NOT_REPORTED','PARTIAL','CONFLICTED','PENDING'].includes(row.status)){setGate(id,'HOLD',`${id}: session ${row.status.toLowerCase()}; repeat`);continue;}
  if(missedReps>=2||adverse>=L.repeatedAdverseForRegression){setGate(id,'REGRESS',`${id}: repeated missed reps, reserve below the prescription, or adverse response`);continue;}
  if(!log){setGate(id,'HOLD',`${id}: no logged set this week; the dose holds until a logged set supports a step`);continue;}
  if(!below(log)&&row.kind!=='ADVERSE'&&log.repsMet===null){setGate(id,'HOLD',`${id}: repetitions not logged; the dose holds (missing repetitions are not a missed target)`);continue;}
  if(!below(log)&&row.kind!=='ADVERSE'&&!Number.isFinite(log.minRir)){setGate(id,'HOLD',`${id}: reps in reserve not logged; the dose holds (missing effort is not an adverse signal)`);continue;}
  if(below(log)||row.kind==='ADVERSE'){setGate(id,'HOLD',`${id}: target not met with at least the prescribed reserve minus one; repeat`);continue;}
  // V1CP D1 LOWER (SSCTR-V1CP Q11): a development step needs the logged reserve at the prescribed RIR or more (tolerance 0); the regression bound stays
  // the prescribed RIR minus one, so a set one short holds and never regresses. Returns and event phases are unchanged.
  if(lowerStrength&&!returning&&DEVELOPMENT.includes(phase)&&Number.isFinite(log.minRir)&&Number.isFinite(log.plannedRir)&&log.minRir<log.plannedRir){setGate(id,'HOLD',`${id}: lower difficulty needs every set at the prescribed reps in reserve or more for a step; repeat`);continue;}
  if(!returning&&easy>=SG.earnedComparableExposures&&DEVELOPMENT.includes(phase)&&!nearEvent){setGate(id,'EARNED',`${id}: target met with at least ${SG.earnedLoggedRirAbovePrescribed} more reps in reserve than prescribed, ${easy} times`);continue;}
  setGate(id,'ADVANCE',`${id}: logged target met with the prescribed reserve`);
 }
 // V1CP F08 (SSCTR-V1CP Q05, Q06, Q07): a week holding window days, waiting for the window-end check or at a reduced rung of the return releases
 // no step for the sports it covers (no step from a reduced week); so does a week whose next week repeats its start. The last week of the return
 // at the held doses is judged by the existing gates (returnLadder: R4).
 const holding=new Set((program.weeks[w]?.adaptations??[]).filter(a=>['WELLBEING_REDUCTION','RETURN_HOLD'].includes(a.kind)&&a.hold).flatMap(a=>Object.entries(a.hold).filter(([,v])=>v).map(([s])=>s)));
 if(holding.size){const runKeys=new Set(Object.values(RUN_GATE_ROLE));for(const k of Object.keys(gates))if(holding.has(runKeys.has(k)?'RUN':'STRENGTH')&&(gates[k]==='ADVANCE'||gates[k]==='EARNED'))gates[k]='HOLD';reasons.push({key:'ALL',gate:'HOLD',why:`This week holds ${[...holding].map(s=>s==='RUN'?'running':'strength').join(' and ')} where it is (a temporary reduction, its return, or a held restart week): no step`});}
 // V1CP P1 (SSCTR-V1CP Q09): the conservative coach counts EARNED as ADVANCE (the planned cadence only: no early release, no consolidation skip).
 if(conservative)for(const k of Object.keys(gates))if(gates[k]==='EARNED'){gates[k]='ADVANCE';reasons.push({key:k,gate:'ADVANCE',why:'Conservative coach: progress on the planned cadence, no early step'});}
 if(systemic){for(const k of Object.keys(gates))if(gates[k]==='ADVANCE'||gates[k]==='EARNED')gates[k]='HOLD';reasons.push({key:'ALL',gate:'HOLD',why:'Converging adverse signals across sessions: hold every step this week'});}
 return {gates,reasons};
}
/** Athlete-specific association: key runs repeatedly adverse after one preceding-session cause, compatible without it. Never causal. */
export function learnedInterference(ledger,asOf,{windowDays=28,minAdverse=2,minCompatible=1}={}){
 const rows=ledger.filter(o=>['RUN:QUALITY','RUN:LONG'].includes(o.context?.sessionType)&&o.context.phaseClass==='BUILD'&&o.comparable&&Date.parse(asOf)-Date.parse(o.observedAt)<=windowDays*86400000);
 const causes=[...new Set(rows.flatMap(o=>o.context.interferenceBefore??[]))],out=[];
 for(const cause of causes){
  const withCause=rows.filter(o=>(o.context.interferenceBefore??[]).includes(cause)),without=rows.filter(o=>!(o.context.interferenceBefore??[]).includes(cause));
  const adverse=withCause.filter(o=>kindOf(o)==='ADVERSE'),good=without.filter(o=>['COMPATIBLE','SURPLUS'].includes(kindOf(o))),badWithout=without.filter(o=>kindOf(o)==='ADVERSE');
  const span=adverse.length?(Math.max(...adverse.map(o=>Date.parse(o.observedAt)))-Math.min(...adverse.map(o=>Date.parse(o.observedAt))))/86400000:0;
  if(adverse.length>=minAdverse&&span>=7&&good.length>=minCompatible&&!badWithout.length&&withCause.every(o=>kindOf(o)!=='COMPATIBLE'))out.push({cause,adverseWith:adverse.length,compatibleWithout:good.length,spanDays:span,sourceEventIds:[...adverse,...good].map(o=>o.eventId),causal:false});
 }
 return out;
}
// A logged set is step evidence when its load is known in kilograms, or for a bodyweight row (no external load); a load in an unknown unit is not.
// The week's last usable log of an exercise decides; an earlier one in the same week travels with it as `earlier`, and an athlete
// confirmation in the planned convention replaces the logged value (SSCTR D45). A conflicted report is no evidence until it is
// corrected: it neither sets nor confirms a load (QRE-R6-14; author-found with SSCTR D52).
// R7-D (R7D-FC-01, on the SSCTR-P4-F01 path): a band or assistance row, like a bodyweight one, carries no kilogram (B0-C04): its readable log,
// its repetitions, is the evidence its progression and its return steps read, never a load.
const loggedLoads=(ev,confirmations={})=>{const out={};for(const r of ev.rows.filter(x=>x.status!=='CONFLICTED'))for(const [id,l] of Object.entries(r.logs??{})){const c=confirmationFor(confirmations,id,l),earlier=Number.isFinite(out[id]?.load)?out[id].load:null;if(c)out[id]={load:c.kg,convention:l.convention,reps:l.reps,confirmed:true,earlier,sessionId:r.sessionId};else if(Number.isFinite(l.load)||!l.unitUnknown&&NO_KG_CONVENTIONS.includes(l.convention))out[id]={load:Number.isFinite(l.load)?l.load:null,convention:l.convention,reps:l.reps,earlier,sessionId:r.sessionId};}return out;};
/**
 * Completed runs for the single-run ceiling (R6-PLANNED-PROGRESSION): executed runs from the completed-work ledger and,
 * while it is recent, the longest current run the athlete reported at intake. Walk/jog counts its jogging minutes.
 */
export function completedRuns(program,ledger,extra=[]){
 const out=[],cap=program.capability;
 if(['EASY_CURRENT','QUALITY_FAMILIAR','EASY_LOW'].includes(cap.run.class)&&Number.isFinite(cap.run.longestMinutes))out.push({date:program.canonical.asOf,minutes:cap.run.longestMinutes,source:'INTAKE_REPORTED_LONGEST'});
 for(const o of ledger){
  const planned=o.context?.runMinutes;if(o.context?.sport!=='RUN'||!planned||!o.actual)continue;
  if(!(o.actual.completed===true||Number.isFinite(o.actual.minutes)&&o.actual.minutes>0))continue;
  out.push({date:o.localDate,minutes:o.context.family==='WALK_JOG'?planned:Number.isFinite(o.actual.minutes)?o.actual.minutes:planned,source:'LEDGER',eventId:o.eventId});
 }
 return [...out,...extra];
}
// ---------- proposal mechanics ----------
/**
 * The local date each exercise was last performed in the reviewed week (SSCTR D52), and the sessions that performed it: a completed or
 * partial execution report of a session that prescribed it and lists it with at least one set; a completed report without exercise
 * details counts for every exercise of its session. A missed, pending or conflicted session performs nothing.
 */
function performedInWeek(ev,ledger){
 const out={},byEvent=new Map(ledger.map(o=>[o.eventId,o]));
 for(const r of ev.rows){
  if(r.sport!=='STRENGTH'||!['COMPLETED','PARTIAL'].includes(r.status))continue;
  const listed=Object.keys(r.logs??{}),ids=listed.length?listed:r.status==='COMPLETED'?r.exercises:[],date=byEvent.get(r.eventId)?.localDate??r.date;
  for(const id of ids){const o=out[id]??={date:null,sessions:[]};if(!(o.date>=date))o.date=date;o.sessions.push(r.sessionId);}
 }
 return out;
}
/**
 * The start of next week from this week's evidence (R7-A.1 C3): the transition of the week as it now stands, gated by its executed sessions,
 * into next week's context. The weekly review's rule; every other handler applies it once the week is complete. `gates` are the caller's
 * when it computed them.
 */
// The weekly review's inputs, read alike by every handler that starts next week from the week's evidence (R7-A.1 C3, QE-R7A1-02): the
// systemic determination (a signal recorded on the week, or converging reports) and every load confirmation the week's reviews carried.
const systemicOf=ctx=>!!ctx.ev.systemicConvergence||(ctx.program.weeks[ctx.w]?.adaptations??[]).some(a=>a.kind==='SYSTEMIC_SIGNAL');
const confirmationsOf=ctx=>Object.assign({},...(ctx.program.weeks[ctx.w]?.adaptations??[]).filter(a=>a.kind==='LOAD_CONFIRMATIONS').map(a=>a.confirmations),ctx.confirmations);
const reviewGates=(ctx,{systemicSignal=false}={})=>weeklyGates(ctx.program,ctx.sk,ctx.w,ctx.ev,ctx.ledger,ctx.asOf,{systemic:systemicSignal||systemicOf(ctx),base:ctx.base});
/**
 * R7-C G02, learned maintenance between cycles (Founder option A, the current approved envelope: R6-PARTIAL-NOISY-LEARNING lets comparable
 * observations inform hold; AEC §1.3 progresses the next cycle under response). With learning consent, when next week's start would take the long
 * run above the long run last executed in a build week to a dose whose comparable observations hold an established adverse association, the
 * long run stays at the dose last executed (maintenance instead of progression); the population rule decides everything else.
 * - Comparable is the envelope's own (SSCTR r12 condition 8): the identical prescription, the same arrangement pool and the BUILD phase class,
 *   within the model's age limit. Established is the model's own confidence (EMERGING or STRONG, direction ADVERSE, never MIXED): one event never
 *   becomes a rule, and the hold lifts by itself once the association no longer stands.
 * - It only ever keeps a dose the athlete executed and the plan prescribed: no new dose, threshold or step size, nothing above the population
 *   start, never causal. Only into a development week of the BUILD class in EASY mode: never a return, restart, walk/jog, event-specific, taper,
 *   race-week, post-event or next-block transition.
 * - It reads the run state next week would start from, so a step the evidence reducer re-credits (it never sees a learned choice) is held again
 *   at the next decision, a consolidation week in between included.
 * - Without learning consent the model is empty and nothing is learned; a revoked consent empties it, so nothing personal stays in force.
 * `skn` is the context of the week entered. Null when nothing is learned.
 */
function learnedMaintenance(ctx,runState,skn){
 const {w,model}=ctx,phase=skn.plan.phases[w+1];
 if(ctx.consent!==true||!model?.purposeAllowed||!allows(ctx.authority,'R6-PARTIAL-NOISY-LEARNING'))return null;
 if(!['BUILD','DEVELOPMENT'].includes(phase)||phaseClassOf(ctx.authority.policy,phase,'EASY')!=='BUILD'||runState?.mode!=='EASY'||!Number.isFinite(runState.long))return null;
 // The dose last executed: the latest complete long run of a build week in EASY mode, outside a consolidation week's planned reduction.
 const last=(ctx.ledger??[]).filter(o=>!o.partial&&!o.conflicted&&o.context?.sessionType==='RUN:LONG'&&o.context.phaseClass==='BUILD'&&o.context.mode==='EASY'&&o.context.phase!=='CONSOLIDATION'&&Number.isFinite(o.context.runMinutes)&&Date.parse(o.observedAt)<=Date.parse(ctx.asOf)).sort((a,b)=>Date.parse(a.observedAt)-Date.parse(b.observedAt)).at(-1);
 const now=last?.context.runMinutes,step=Math.min(skn.c.schedule.longRunMinutes??skn.c.schedule.runMinutes,runState.long);
 if(!Number.isFinite(now)||step<=now)return null;
 const target=hash(easyPrescription(step,{family:'LONG',cue:skn.op.run.effortCues.EASY_CONVERSATIONAL})),arrangementId=ctx.program.weeks[w+1]?.arrangementId??ctx.program.weeks[w].arrangementId;
 const e=evidenceFor(model,{sessionType:'RUN:LONG',phaseClass:'BUILD',plannedHash:target,arrangementId},{asOf:ctx.asOf});
 if(e.direction!=='ADVERSE'||!['EMERGING','STRONG'].includes(e.confidence))return null;
 const reason=`Learned for you (an association, not a cause): your ${step}-minute long runs were followed by an adverse response ${e.adverseCount} times over ${Math.round(e.spanDays)} days, so the long run stays at the ${now} minutes you last ran instead of stepping up to ${step}; it steps up again once that pattern no longer stands (observations older than ${model.policy.maximumAgeDays} days no longer count)`;
 return {runState:{...runState,long:now},reason,pattern:{kind:'LEARNED_MAINTENANCE',sessionType:'RUN:LONG',heldAtMinutes:now,stepToMinutes:step,evidence:{direction:e.direction,confidence:e.confidence,informativeCount:e.informativeCount,adverseCount:e.adverseCount,spanDays:e.spanDays,sourceEventIds:clone(e.sourceEventIds)},causal:false,automaticDoseAuthority:false,basis:'R6-PARTIAL-NOISY-LEARNING'}};
}
/**
 * The weekly review's rule (R7-A.1 C3): next week's start from this week's evidence, applied to the start the decision plans from. `start` is
 * that start: the PlanningView of this week (planningBase, state model) or this week as a composition re-planned it from that view; `week` is the
 * week's rows as they stand. A planning transition: it writes the projection's next start, never history. With learning consent the long run's
 * step may be held by learnedMaintenance (R7-C G02), returned as `learned` so the caller's record names it.
 */
function evidenceStart(ctx,{week,start},skn,{gates=null}={}){
 const {w}=ctx,g=gates??reviewGates(ctx).gates,evidenceGates={ALL:'HOLD',...g},run=advanceRun(skn,start.run,w,evidenceGates),learned=learnedMaintenance(ctx,run,skn);
 return {runState:learned?.runState??run,strengthState:advanceStrength(skn,start.strength,w,usedInWeek(week),evidenceGates,loggedLoads(ctx.ev,confirmationsOf(ctx)),{performed:performedInWeek(ctx.ev,ctx.fullLedger??ctx.ledger)}),...(learned?{learned}:{})};
}
const evidenceRule=ctx=>(view,skn)=>evidenceStart(ctx,{week:view.weeks[ctx.w],start:view.stateTrace[ctx.w]},skn);
/** A composition's question as a decision, with its typed payload when it has one (R7-C G01: UNREPORTED_TRAINING). */
const askOf=x=>({action:'ASK',reason:x.ask,missingInputs:x.missingInputs,...(x.question?{question:x.question}:{})});
/** The run prescriptions still ahead of a decision, per week from its own week, as a sorted list of digests (a multiset). */
const runDosesAhead=(program,ahead,from)=>program.weeks.filter(x=>x.index>=from).map(x=>x.sessions.filter(s=>s.sport==='RUN'&&s.prescription&&s.status!=='SKIPPED'&&ahead(s)).map(s=>hash(s.prescription)).sort());
/** A proposal plans no run dose when every run prescription still ahead in it is one the plan already had ahead in the same week: strength only,
 * or run sessions skipped or moved within their week at the doses they had. */
function plansNoRunDose(ctx,proposal){
 const was=runDosesAhead(ctx.program,ctx.ahead,ctx.w),now=runDosesAhead(proposal,ctx.ahead,ctx.w);
 return now.length===was.length&&now.every((list,k)=>{const pool=[...was[k]];return list.every(h=>{const i=pool.indexOf(h);if(i<0)return false;pool.splice(i,1);return true;});});
}
/**
 * R7-C P3-02, unknown never earns execution credit, whichever decision is made. While the run doses still ahead depend on unreported training
 * (runGapInForce), a decision cannot leave a run dose in force: the stored doses are a projection over sessions with no report (credit), and the
 * facts alone read that window as zero. So:
 * - a clinical route, a refusal or a question of the decision's own about something else leaves nothing in force and stands; a return report
 *   declares an interruption, a known stop: its handler composes the re-entry with the days it declares and asks about what they do not cover;
 * - a change that plans no run dose (strength only, or sessions skipped or moved within their week at the doses they had) keeps its change,
 *   and the same question stays with it, pending: the run doses ahead stay as they were, never validated (plan validity REQUIRES_RECONCILIATION);
 * - any other decision (a KEEP, which would validate the doses ahead, a re-plan, which would derive new run doses from that window, or its
 *   own question about a later week's unreported training) is this week's UNREPORTED_TRAINING question, the one the weekly review asked for
 *   it, with no proposal: neither the projection (credit) nor the entry (zero).
 */
function heldByRunGap(ctx,gap,d){
 const status=d.status??(d.action==='ASK'?'ASK':null),unreported=d.question?.kind==='UNREPORTED_TRAINING';
 // V1CIB CF-OBS-1: a readiness restart that applies the break the record kept during the hold is that break's return, so it decides the stop itself,
 // as a return report does (the break is the athlete's report of those days); a restart with no kept break is held by the question as before.
 const keptReturn=d.readinessRestart&&d.action==='REESTABLISH'&&!!ctx.keptBreak;
 if(ctx.kind==='RETURN_AFTER_PAUSE'||keptReturn||['CLINICAL_HUMAN_REQUIRED','ASK','HOLD','UNSUPPORTED'].includes(status)&&!unreported)return d;
 if(!unreported&&d.proposal&&plansNoRunDose(ctx,d.proposal))return {...d,question:clone(gap.question),missingInputs:[...gap.missingInputs],reason:`${d.reason}; the run sessions ahead stay as they were and wait for an answer: ${gap.ask}`};
 return {...askOf(gap),counterfactuals:[counter(d.action??'KEEP',d.action??'KEEP',false,'It would keep or plan run doses that depend on training with no report: the projection would credit it, the reviewed entry would read it as zero'),counter('ASK','ASK',true,'Unreported training counts neither as done nor as not done; the athlete’s report decides',{selected:true})]};
}
/** R7-C SSCTR-SD-03: the reactive signal a valid reference state's pending question holds for week w (withReference), or null. */
function heldSignal(st,w){const s=st?.pending?.signal;return s&&typeof s==='object'&&Object.hasOwn(REACTIVE,s.kind??'')&&s.weekIndex===w?s:null;}
/** R7-C SSCTR-SD-03: a held reactive signal decided again, with the answer, by its own handler (and authority) on the decision's factual state. */
function replayHeld(ctx,s){
 const review={...ctx.review,...(s.signals?{signals:clone(s.signals)}:{}),...(s.targetSessionId!==undefined?{targetSessionId:clone(s.targetSessionId)}:{})};
 const d=HANDLERS[s.kind]({...ctx,kind:s.kind,review});
 // Still asked about (a later week's unreported training, say): no answer has landed for the signal yet; it keeps waiting with the question.
 if(d.question?.kind==='UNREPORTED_TRAINING')return null;
 return {...d,reason:`The ${REACTIVE[s.kind]} reported on ${localDate(s.asOf,ctx.program.timezoneOffsetMinutes??0)} with the question is re-evaluated with the answer: ${d.reason}`};
}
function finishProposal(program,sk,next,decision){
 const proposal=clone(program);proposal.weeks=next.weeks;proposal.stateTrace=next.stateTrace??program.stateTrace;
 // CCP-PLAN-2 phase A (SSCTR recheck D1): the review that first re-plans a plan under the plan-quality view says once why the doses changed; the
 // plan then carries the view (ruleView) and the note leaves at the next review. Without the view nothing here applies.
 const view=sk?.op?.planQuality?.version??null;
 if(view){const rest=(proposal.negotiation??[]).filter(n=>n.id!=='PLAN_RULES_UPDATED');
  if(proposal.ruleView!==view){proposal.ruleView=view;proposal.negotiation=[...rest,{id:'PLAN_RULES_UPDATED',blocking:false,informational:true,ruleView:view,detail:'Your plan now follows the updated training rules: fuller strength sessions (main lifts at 3 sets, accessories at their own rep ranges) and, once your easy weeks are done, a weekly structured run. Nothing you already did changes.',options:['Got it']}];}
  else if(rest.length!==(proposal.negotiation??[]).length)proposal.negotiation=rest;}
 // The earlier contexts still in force for some weeks travel with the program (R7-A.1 C2).
 if('contextBefore' in next){if(next.contextBefore)proposal.contextBefore=clone(next.contextBefore);else delete proposal.contextBefore;}
 // So do the novice (density-capped) templates of the context in force (B0-C08; QE-R7B-R2-01): a change that rebuilt them stores them, one whose
 // context has none removes them; whether a week is capped stays the state's (densityCappedAt). Nothing else is copied.
 if('noviceTemplates' in next){if(next.noviceTemplates)proposal.noviceTemplates=clone(next.noviceTemplates);else delete proposal.noviceTemplates;}
 if(next.schedule)proposal.schedule=clone(next.schedule);if(next.canonical)proposal.canonical=clone(next.canonical);if(next.templates)proposal.templates=clone(next.templates);if(next.arrangementSessions){proposal.arrangementSessions=clone(next.arrangementSessions);proposal.arrangement=Object.fromEntries(Object.entries(next.arrangementSessions).map(([k,v])=>[k,{id:v.id,quality:v.quality,perm:v.perm,runFirstOnShared:v.runFirstOnShared}]));}if(next.phases)proposal.phases=clone(next.phases);if(next.negotiation)proposal.negotiation=clone(next.negotiation);if(next.blocks)proposal.blocks=clone(next.blocks);if(next.goal)proposal.goal=clone(next.goal);
 // The completion negotiation follows the proposal's own race-week state, so a restart or a goal change applied by a review carries it (SSCTR D47).
 // V1CP Fix-Forward NB-2 (SSCTR-FF-Q2 (b)): a race that is the athlete's own event inside a reduction, return or restart gets no completion item.
 const rw=proposal.phases?.raceWeek,ownRace=Number.isInteger(rw)&&!!proposal.weeks[rw]?.sessions.some(s=>s.role==='RACE'&&s.ownEvent),raceState=proposal.goal?.run?.event&&Number.isInteger(rw)&&!ownRace?proposal.stateTrace[rw]?.run:null;
 const item=raceState?eventCompletionItem({...sk,goal:proposal.goal,plan:proposal.phases},raceState):null,list=proposal.negotiation??[],at=list.findIndex(n=>n.id==='EVENT_AMBITIOUS_FOR_CURRENT_RUNNING');
 if(at>=0||item)proposal.negotiation=at>=0?list.flatMap((n,i)=>i!==at?[n]:item?[item]:[]):[...list,item];
 // V1 Final Closure (SSCTR R-02; Amendment 1, on reprojection): the marathon's projection note is the proposal's own. It is recomputed from the
 // proposal, and when race day is a completion the completion note above replaces it.
 if((proposal.negotiation??[]).some(n=>n.id==='MARATHON_PROJECTION')||proposal.goal?.run?.event?.kind==='MARATHON'&&raceState){const note=raceState?marathonProjectionItem({...sk,goal:proposal.goal,plan:proposal.phases},raceState,proposal.weeks):null;proposal.negotiation=[...(proposal.negotiation??[]).filter(n=>n.id!=='MARATHON_PROJECTION'),...(note?[note]:[])];}
 proposal.revision=program.revision+1;proposal.decisions=[...program.decisions,decision];delete proposal.hash;proposal.hash=programHash(proposal);return proposal;
}
const changedSessions=(a,b)=>{let n=0;const old=new Map(a.weeks.flatMap(w=>w.sessions.map(s=>[s.id,hash(s.prescription)])));for(const w of b.weeks)for(const s of w.sessions)if(old.get(s.id)!==hash(s.prescription))n++;return n;};
function immutabilityErrors(program,next,asOfLocal,ahead=s=>s.date>asOfLocal){
 const errors=[],old=new Map(program.weeks.flatMap(w=>w.sessions.map(s=>[s.id,s])));
 for(const w of next.weeks)for(const s of w.sessions){const o=old.get(s.id);if(o&&!ahead(o)&&hash(o.prescription)!==hash(s.prescription))errors.push('pastSessionRewritten:'+s.id);}
 for(const [id,o] of old)if(!ahead(o)&&!next.weeks.some(w=>w.sessions.some(s=>s.id===id)))errors.push('pastSessionRemoved:'+id);
 return errors;
}
function horizonSummary(sk,program,next,{w,changed}){
 const before=peakOf(program.weeks),after=peakOf(next.weeks),raceWeek=sk.plan.raceWeek,target=runTarget(sk);
 const lastStrength=weeks=>{const s=[...weeks].reverse().flatMap(x=>x.sessions).find(x=>x.sport==='STRENGTH'&&x.prescription&&x.prescription.exercises.some(e=>e.load.mode==='KNOWN'));return s?Object.fromEntries(s.prescription.exercises.filter(e=>e.load.mode==='KNOWN').map(e=>[e.id,e.load.value])):{};};
 return {H0_SESSION:changed?`${changed} future session prescription(s) differ; completed sessions unchanged`:'No session changes',H1_WEEK:`Week ${w+1}: planned run ${next.weeks[w+1]?.plannedRunMinutes??'-'} min (was ${program.weeks[w+1]?.plannedRunMinutes??'-'}), strength sets ${next.weeks[w+1]?.plannedStrengthSets??'-'} (was ${program.weeks[w+1]?.plannedStrengthSets??'-'})`,H2_BLOCK:`Block ${sk.blocks.find(b=>w+1>=b.startWeek&&w+1<b.endWeekExclusive)?.family??'-'} intent kept: ${BLOCK_INTENT[sk.plan.phases[w+1]]??'end of horizon'}`,H3_GOAL_EVENT:raceWeek!==null?`Long-run peak ${after.long} min (planned ${before.long}, target ${target}); race week ${next.weeks[raceWeek]?.sessions.some(s=>s.role==='RACE')?'intact':'missing'}`:`Final planned known loads ${JSON.stringify(lastStrength(next.weeks))} (planned ${JSON.stringify(lastStrength(program.weeks))}); long run ${after.long} (planned ${before.long})`};
}
// ---------- main ----------
export function evaluateProgram(program,input,options={}){
 const official=clone(input?.officialPlanState??program?.officialPlanState??null);
 const base={runtimeVersion:'R6-1',mode:'SHADOW',applied:false,proposal:null,officialPlanState:official,appliedState:clone(official),completedWork:clone(program?.completedWork??[]),horizonsConsidered:HORIZONS,qualityAssessment:{assessor:'RUNTIME_SELF_CHECK',independent:false,class:'UNREVIEWED'},missingInputs:[],counterfactuals:[]};
 // V1CP Fix-Forward D5 (SSCTR-FF-Q9): every clinical route carries a guidance level; a route no warning sign caused (persistence, a recurrence, a
 // clinical reason or category, an eligibility flag, pain with a substitution) carries the professional assessment.
 // V1CP Fix-Forward cycle (QRE-FF-03): the level follows the final status, so the clinical dependency the reference preserves carries it too.
 const guided=r=>r.status==='CLINICAL_HUMAN_REQUIRED'&&!r.guidance?{...r,guidance:{level:'PROFESSIONAL_ASSESSMENT',wordingStatus:'INTERIM_PENDING_G04'}}:r;
 const finish=(status,action,reason,extra={})=>freeze(withHoldFact(program,input,guided(withReference(program,input,{...base,status,action,reason,...extra}))));
 if(!validProgram(program))return finish('HOLD','HOLD','Program integrity or version is invalid');
 // The repertoire authority is read at the review's date; the program must have been planned under the same catalog (R7-B, fail closed).
 const authority0=r6Authority(viewOptions(program,options)),authority={...authority0,repertoire:authority0.repertoire??repertoireAuthority({...options,asOf:typeof input?.asOf==='string'?input.asOf:null})};
 if(!authority.policy||authority.policyHash!==program.policyHash||!allows(authority,'R6-PLANNED-PROGRESSION'))return finish('UNSUPPORTED','UNSUPPORTED','Current independent program authority is missing or does not match the program policy');
 if(!authority.repertoire.valid||program.repertoire?.catalogSha256!==authority.repertoire.catalogSha256)return finish('UNSUPPORTED','UNSUPPORTED','The program was not planned under the bound repertoire catalog, or that catalog and its SSCTR records are unavailable');
 // V1 Final Closure (V1X-EVENTS, fail closed): a program planned for an extension event is reviewed only under the same extension bytes, enabled.
 {const k=program.goal?.run?.event?.kind;if(EVENT_BOUNDARIES[k]&&(!allowsEvent(authority.eventExtension,k)||program.eventExtension?.sha256!==authority.eventExtension?.sha256))return finish('UNSUPPORTED','UNSUPPORTED','The program was planned for an event whose recipe is not enabled, or under other extension values; nothing is decided on it');}
 const errors=[],missing=[],kind0=KIND_ALIASES[input?.event?.kind]??input?.event?.kind,tz=program.timezoneOffsetMinutes??0,asOf=utcTimestamp(input?.asOf);
 // R7-D Phase 3.1 (QE-R7D-P3-01, P3-F01; Founder D2: fact retention is not decision application): a break a review declares is a fact whatever
 // event carried it and whatever that review decided. The record keeps it (INTERRUPTION_DECLARED) until a return applies it or a newer
 // declaration replaces it (retainedBreak); a review that states no break of its own reads the one the record holds as if it stated it, so every
 // later decision decides it exactly as the same break stated again there: the return re-enters from it, another event kind asks, a clinical
 // route still comes first (and a break with a clinical reason routes clinically again, F08). The event that carried it is never applied with it.
 const carriedAll=Array.isArray(input?.actualLedger)?input.actualLedger.filter(isDeclaration):[];
 // V1CP Situation 3 (QRE-V1CP-08, C-Q08-3): a plan made from the record reads the breaks declared by its creation day as the previous plan's
 // history (the restart read them and needed the declaration for a clinical one); they still travel with the record.
 const madeFrom=program.canonical?.restart?.fromRecord&&isoDay(program.canonical.restart.asOf)?Date.parse(onDate(program.canonical.restart.asOf,1)+'T00:00:00Z')-(program.timezoneOffsetMinutes??0)*60000:null;
 // V1CP Fix-Forward SEC-V1CPR-05: a plan that names the breaks its restart read excludes exactly those (by event id); a break declared under the
 // new plan on its first day stays a break of the new plan. A plan without the list keeps the day reading above.
 const readIds=program.canonical?.restart?.fromRecord&&Array.isArray(program.canonical.restart.readBreakIds)?new Set(program.canonical.restart.readBreakIds):null;
 const carried=readIds?carriedAll.filter(r=>!readIds.has(r.eventId)):madeFrom===null?carriedAll:carriedAll.filter(r=>!(Date.parse(r.declaredAt)<madeFrom));
 // V1CP F08 (DR-148): the record's Situation 1 and Situation 2 facts are their own channel (RC-07): carried unchanged and append-only, never
 // observations and never declared breaks.
 const f08Carried=Array.isArray(input?.actualLedger)?input.actualLedger.filter(isF08Fact):[];
 const declared=asOf&&input?.event?.id?newDeclaration(program,input,asOf,carried):null;
 // R7-D Phase 3.2 (SSCTR-P31-F02; Founder: no last-write-wins over unresolved facts): the breaks the record holds and no return applied, with the
 // one this review states, read as interruptions (keptBreaks). One is read as Phase 3.1 reads its declaration; several never replace each other.
 // R7-D Phase 3.5 (QRE2-P34-01): a review whose break restates one the latest return read (restatedBreak: its facts again, its start time apart)
 // states that break's report, never a break of its own: the record keeps it (declared), a re-read of that return reads it (recordedStop), and the
 // review is decided as if it stated no break.
 const restated=asOf&&declaresBreak(input)?restatedBreak(program,carried,asOf,input,declared):null,stated=restated?{...input,interruption:undefined}:input;
 const kept=asOf?keptBreaks(program,carried,asOf,stated,declared):null,read=kept?.read??null;
 const retained=read&&!read.own?read.live.row:null,review0=read&&read.live.i!==stated.interruption?{...stated,interruption:clone(read.live.i)}:stated;
 // R7-D Phase 3.4 (PCG-R7D-F08-r1, R-F08-1): a kept episode one of whose reports was classed clinical stays clinical: the review carries that
 // episode's route (EPISODE_CLINICAL, a symbol: never serialized or hashed), which its clinical screen takes whatever the report in force restates.
 // V1CP F08 Situation 2 (DR-148, RC-08, RC-15): a complete readiness declaration is the act that opens the sporting restart from a clinical hold;
 // its own decision does not take the episode's route (the handler binds it to the holds on record). Current signs still route first (the
 // eligibility gate above), and an incomplete declaration keeps the hold (readinessRestart).
 const programmedSports=[...(program.capability?.run?.programmed?['RUN']:[]),...(program.capability?.strength?.programmed?['STRENGTH']:[])];
 const readinessOk=kind0==='READINESS_DECLARATION'&&!declaresBreak(input);
 const review=read?.clinicalCause&&!readinessOk?Object.assign({...review0},{[EPISODE_CLINICAL]:episodeClinical(read,tz)}):review0;
 // The record a decision returns before it reads the review's reports keeps the break this review declares (a clinical route, a question).
 const keep=extra=>declared&&(input.actualLedger===undefined||input.actualLedger===null||Array.isArray(input.actualLedger))?{...extra,actualLedger:[...clone(input.actualLedger??[]),declared]}:extra;
 // R7-D DX-02: a declared interruption is a known stop whatever event carries it, never dependent on a pending question. A weekly review that
 // declares one is decided as the return report of that interruption, with the return handler's own clinical screen, episode identity and
 // re-entry (the same facts give the same factual state and re-entry); another event kind that declares one is screened clinically and asked
 // (breakCarrierAsk): it would otherwise apply its own change on a plan the interruption has made stale.
 const kind=kind0==='WEEKLY_REVIEW'&&declaresBreak(review)?'RETURN_AFTER_PAUSE':kind0;
 if(review?.version!==REVIEW_VERSION||review?.synthetic!==true||review?.purpose!=='SHADOW_REFERENCE')errors.push('syntheticReviewContract');
 if(!asOf)errors.push('asOf.timezoneAwareTimestamp');
 // V1CP Fix-Forward SB-4 (SEC-V1CPR-02 a): an event id is a non-empty string, or nothing is decided (a number or an empty id could not key the record).
 if(typeof review?.event?.id!=='string'||!review.event.id.trim()||!REVIEW_KINDS.includes(kind))errors.push('event.id/kind');
 const w=review?.weekIndex,week=program.weeks[w];
 if(!Number.isInteger(w)||!week)errors.push('weekIndex');
 const asOfLocal=asOf?localDate(asOf,tz):null;
 if(week&&asOfLocal&&(asOfLocal<week.startDate||asOfLocal>onDate(week.startDate,6)))errors.push('weekIndex/asOf chronology');
 // #161 (safety, fail closed; AMENDMENT-8) and #161 C1/C3, #193 (AMENDMENT-9): a well-formed review whose only fault is its date (before the plan's
 // first week, where the host names no week: an integer index of 0 or below; after the plan's last week, where the host names no week either: an
 // integer index past the last; or outside the week it names) takes the clinical routes a review on a day of the plan takes, and only those: a
 // warning sign answered yes (signRoute: its guidance level and the signs named), a clinical eligibility flag (the gate below), the clinical hold
 // or dependency the record or the reference state keeps (the guard below), and a declared break whose reason screens clinical (clinicalRoute,
 // before the decision step; it routes an exercise substitution reported with pain as well). Every other answer to it is the chronology HOLD,
 // unchanged: nothing is planned from it. What a clinical route keeps is kept as on any day: the clinical hold (CLINICAL_HOLD on the record), a
 // declared break, and (AMENDMENT-10, #202) the session reports the review carries, on all four routes (recordedFacts: CF-OBS-1, CCP-79 item 5). The
 // hold persists until a readiness declaration releases it: on a day of the plan, or (AMENDMENT-10, #201) after the plan's last day, where the
 // declaration is recorded (READINESS_DECLARED, bound to the holds on record) with nothing planned on the ended plan, and the new plan (restartIntake)
 // applies the restart floor (C-Q08-2). Before week 1 a declaration still releases nothing (day 1 is a day of the plan). A malformed review
 // (contract, event, a week index that is not an integer, or names no week while the date is inside the plan) still decides nothing (QRE-AIF-01,
 // QRE-CORE-R2-01).
 const preStart=!!asOfLocal&&Number.isInteger(w)&&w<=0&&!!program.weeks[0]&&asOfLocal<program.weeks[0].startDate;
 const lastWeek=program.weeks[program.weeks.length-1],postEnd=!!asOfLocal&&Number.isInteger(w)&&w>=program.weeks.length&&!!lastWeek&&asOfLocal>onDate(lastWeek.startDate,6);
 const dateOnly=errors.length>0&&errors.every(e=>e==='weekIndex/asOf chronology'||(preStart||postEnd)&&e==='weekIndex');
 const dateHold=()=>finish('HOLD','HOLD','Review contract or chronology failed validation',{errors});
 // V1CIB CF-OBS-1 (PCG-V1CPFF-CFOBS1-r1 Q3: facts are still recorded): on a clinical route, the session reports this review carries are recorded as on
 // any review (normalized and bound), with the break it declares; nothing is planned. A malformed report keeps the record unchanged (null).
 const recordedFacts=()=>{
  if(!(Array.isArray(review.observations)&&review.observations.length&&(review.actualLedger==null||Array.isArray(review.actualLedger))))return null;
  try{const prior=Array.isArray(review.actualLedger)?clone(review.actualLedger.filter(o=>!isDeclaration(o)&&!isF08Fact(o))):[];
   const n=normalizeObservations(review.observations,{incoming:true,athleteId:program.athleteId,asOf,prior,maximumAgeDays:36500,futureSkewSeconds:authority.policy.operational.learning.futureClockSkewSeconds,timezoneOffsetMinutes:tz,loadIncrements:{...authority.policy.operational.strength.smallestIncrement,SINGLE_IMPLEMENT:incrementFor(authority.policy.operational.strength,'SINGLE_IMPLEMENT'),MACHINE_STACK:incrementFor(authority.policy.operational.strength,'MACHINE_STACK')},recordArrival:true});
   const {bound,unbound}=bindObservations(program,n.accepted,authority.policy.operational.hybrid,authority.policy,options[READS_COMPLETION]);
   return [...bound,...unbound,...n.supersededRows,...clone(carriedAll),...clone(f08Carried),...(declared?[declared]:[])];}catch{return null;}
 };
 // AMENDMENT-10 (#202): the record a clinical route outside the plan returns: the session reports with the break (recordedFacts), else the break.
 const recordedOr=extra=>{const recorded=recordedFacts();return recorded?{...extra,actualLedger:recorded}:keep(extra);};
 if(dateOnly){const s=[...new Set([review.wellbeing,review.wellbeingCheck,review.readiness].flatMap(signsYesIn))];
  if(s.length){const r=signRoute(s);return finish('CLINICAL_HUMAN_REQUIRED','CLINICAL_HUMAN_REQUIRED',r.reason,recordedOr({guidance:r.guidance,warningSigns:r.warningSigns}));}}
 if(errors.length&&!dateOnly)return dateHold();
 const el=review.eligibility&&typeof review.eligibility==='object'?review.eligibility:null;
 // CCP-79 (#79 items 1, 2 and 5; Founder decision on #79, 2026-11-27): the warning signs and exercise-response items this review answers yes are read
 // before the eligibility screen. A sign answered yes takes its clinical route (signRoute: the higher guidance level of the items answered yes) when
 // the screen is missing, out of date or not after race day, instead of the ASK for the screen (item 1), and when the screen states a clinical flag,
 // instead of the flag's default professional assessment (item 2). Either clinical route records the session reports this review carries, as a
 // standing hold does (CF-OBS-1, recordedFacts): a safety alert never discards the facts of a session (item 5). Without a sign answered yes, every
 // answer below is the frozen one.
 const signsYes=[...new Set([review.wellbeing,review.wellbeingCheck,review.readiness].flatMap(signsYesIn))],signed=signsYes.length?signRoute(signsYes):null;
 // V1CIB CF-OBS-1: the session reports a clinical route records (recordedFacts, above).
 const clinicalGate=reason=>{const recorded=recordedFacts(),extra=signed?{guidance:signed.guidance,warningSigns:signed.warningSigns}:{};
  return finish('CLINICAL_HUMAN_REQUIRED','CLINICAL_HUMAN_REQUIRED',signed?signed.reason:reason,recorded?{...extra,actualLedger:recorded}:keep(extra));};
 // A clinical flag that means yes in any form routes to a human; any other non-boolean flag is asked below (SSCTR R6).
 if(el&&(CLINICAL_KEYS.some(k=>isYes(el[k]))||['CLINICAL','PAIN_OR_INJURY'].includes(typeof el.status==='string'?el.status.trim().toUpperCase():el.status)))return clinicalGate('A current clinical flag routes to qualified human assessment; no dependent prescription or return recipe');
 // An assessment date that is not a date is no assessment at all (QRE-R6-05).
 const assessedDay=dayOf(el?.assessedAt);
 if(!el||el.status!=='NONCLINICAL_CONFIRMED'||!assessedDay||dayGap(assessedDay,asOfLocal)<0||dayGap(assessedDay,asOfLocal)>14||CLINICAL_KEYS.some(k=>typeof el[k]!=='boolean'))missing.push('eligibility.currentAssessment');
 // AMENDMENT-10 (QRE P2-2): outside the plan the answer is the chronology HOLD; it keeps the break this review declares, as the ASK does on a day of
 // the plan, so the review that follows reads it (and its clinical screen) instead of losing it.
 if(missing.length)return signed?clinicalGate(null):dateOnly?finish('HOLD','HOLD','Review contract or chronology failed validation',keep({errors})):finish('ASK','ASK','Current eligibility must be assessed; unknown is neither clearance nor illness',keep({missingInputs:missing}));
 // After the race, redevelopment needs an eligibility and function check dated on or after race day (SSCTR D04).
 const ph=program.phases,raceDate=Number.isInteger(ph?.raceWeek)?onDate(program.startDate,ph.raceWeek*7+ph.raceDay):null;
 if(!dateOnly&&raceDate&&asOfLocal>=raceDate&&(['RACE_WEEK','POST_EVENT'].includes(ph.phases[w])||ph.phases[w+1]==='NEXT_BLOCK')&&dayGap(raceDate,assessedDay)<0)return signed?clinicalGate(null):finish('ASK','ASK','After the race, an eligibility and function check dated on or after race day is needed before the next steps',keep({missingInputs:['eligibility.assessedOnOrAfterRace']}));
 // V1CIB CF-OBS-1: the reference state's own clinical continuation, else the hold the record holds (the source of truth).
 const guard=previousValidity(program,review,{readiness:readinessOk})??recordHoldGuard(program,review,{readiness:readinessOk});
 // An integrity refusal reads nothing of the review; a standing clinical route or a question still keeps the break it declares.
 // V1CP Fix-Forward cycle (SEC-FFR-02; D5, SSCTR-FF-Q9): while a clinical dependency stands, the items this review answers yes still set the guidance
 // level and the wording (a chest pain reported during a hold advises urgent care), as they do outside a hold.
 // AMENDMENT-10 (QRE P3-4): outside the plan an integrity refusal (HOLD) is answered as on a day of the plan, with its own reason (below); any other
 // non-clinical answer of the guard (a question) is the chronology HOLD.
 if(guard&&dateOnly&&!['CLINICAL_HUMAN_REQUIRED','HOLD'].includes(guard.status))return dateHold();
 if(guard){const yes=guard.status==='CLINICAL_HUMAN_REQUIRED'?[...new Set([review.wellbeing,review.wellbeingCheck,review.readiness].flatMap(signsYesIn))]:[],sign=yes.length?signRoute(yes):null;
  // V1CIB CF-OBS-1: while a clinical dependency stands, the session reports this review carries are recorded (recordedFacts, above); nothing is planned.
  const recorded=guard.status==='CLINICAL_HUMAN_REQUIRED'?recordedFacts():null;
  return finish(guard.status,guard.status,sign?sign.reason:guard.reason,(guard.status==='HOLD'?x=>x:recorded?x=>({...x,actualLedger:recorded}):keep)({missingInputs:guard.missingInputs??[],...(sign?{guidance:sign.guidance,warningSigns:sign.warningSigns}:{})}));}
 if(review.observations!==undefined&&review.observations!==null&&!Array.isArray(review.observations))return finish('HOLD','HOLD','Observations must be a list of execution reports',{errors:['observations.array']});
 if(review.actualLedger!==undefined&&review.actualLedger!==null&&!Array.isArray(review.actualLedger))return finish('HOLD','HOLD','The completed-work ledger must be a list',{errors:['actualLedger.array']});
 // V1CP Fix-Forward SB-3 (SEC-V1CPR-01; SEC-V1CPI-04 required; QRE-V1CP-10): a recovery or readiness row that cannot be read with integrity for this
 // athlete (another athlete's, altered, malformed, a check without its report) holds the decision: a hold, a restriction or an episode is never read
 // as absent because its row is unreadable. Rows dated after this decision's clock are causal history (never read), not an integrity failure.
 const badF08=unreadableF08(f08Carried,{athleteId:program.athleteId});
 if(badF08)return finish('HOLD','HOLD',`${badF08.total} recovery or readiness record row${badF08.total>1?'s':''} cannot be read with integrity for this athlete (another athlete's, altered, malformed, or a check without its report): nothing is planned over ${badF08.total>1?'them':'it'}; send this athlete's record as kept`,{errors:['record.f08Unreadable'],unreadable:clone(badF08)});
 // V1CIB CF-OBS-1 (device change, a restored or stale plan): a readiness declaration on record is applied by the plan that follows it (its restart, or a
 // new plan made from it). A plan without it is older than the record: planning on it would drop the restart's floor and the sports still held, so
 // nothing is decided until the plan stored with this record is sent.
 // AMENDMENT-10 (#201): a declaration recorded after this plan's last day was never this plan's to apply (the new plan applies it); a review after
 // that day, the only one that can read it, plans nothing (dateOnly), so it is not held as behind the record.
 {const last=standingHolds(readableF08(f08Carried,{athleteId:program.athleteId,at:Date.parse(asOf)})).lastReady;
  const afterThisPlan=!!last&&postEnd&&localDate(utcTimestamp(last.declaredAt)??last.declaredAt,tz)>onDate(lastWeek.startDate,6);
  if(last&&!afterThisPlan&&!(program.decisions??[]).some(d=>d?.eventId===last.eventId)&&program.canonical?.restart?.readinessEventId!==last.eventId)return finish('HOLD','HOLD','This plan is older than your record: a readiness declaration on record is not in it. Nothing is planned on an older plan; send the plan stored with this record',{errors:['program.behindRecord']});}
 // V1 Final Closure (Founder, 2026-11-11): the temporary reduction (F08 Situation 1) is outside V1. A V1 record never holds one of its reports; a
 // record that does was not kept by V1, and nothing is planned over rules V1 does not run (fail closed, typed).
 if(options.scope===V1_SCOPE&&(f08Carried.some(x=>x?.fact===WELLBEING_DECLARED)||program.weeks.some(x=>(x.adaptations??[]).some(a=>a?.kind==='WELLBEING_REDUCTION'))))return finish('HOLD','HOLD','This record holds a temporary-reduction report, which this version does not plan from: nothing is planned over it',{errors:['record.outsideV1Scope'],unavailable:clone(V1_UNAVAILABLE.TEMPORARY_REDUCTION)});
 if(review.loadConfirmations!==undefined&&review.loadConfirmations!==null&&!Array.isArray(review.loadConfirmations))return finish('HOLD','HOLD','Load confirmations must be a list',{errors:['loadConfirmations.array']});
 // Block choices (QE-R7B-08): a list of ladder steps, main-lift changes with their reason, or keeping or declining the harder session; anything
 // else is asked. They are applied only by the weekly review of a complete week (the block-boundary step); never silently dropped.
 if(review.choices!==undefined&&review.choices!==null&&!Array.isArray(review.choices))return finish('HOLD','HOLD','Choices must be a list',{errors:['choices.array']});
 const blockChoices=Array.isArray(review.choices)?review.choices:[],knownChoice=c=>!!c&&typeof c==='object'&&(['LADDER_STEP','MAIN_CHANGE'].includes(c.type)||c.offer==='RUN_QUALITY_GRADUATION'&&['ACCEPT','DECLINE'].includes(String(c.decision).toUpperCase()));
 const unknownChoices=blockChoices.some(c=>!knownChoice(c));
 const consent=(review.learningConsent??program.learningConsent)===true;
 let model=review.athleteModel;
 if(model!==undefined&&model!==null&&(typeof model!=='object'||!validateLearningModel(model)||model.athleteId!==program.athleteId||Date.parse(model.asOf)>Date.parse(asOf)))return finish('HOLD','HOLD','Athlete model integrity, ownership or clock is invalid');
 // AMENDMENT-9 (#161 C1 b, #193): a review whose only fault is its date reaches the clinical screen of a declared break here, as the decision step
 // reads it (clinicalRoute: the break's reason, or the clinical episode the record keeps); a readiness declaration has none. Nothing else is decided.
 // AMENDMENT-10 (#202): the route records the session reports the review carries, as on a day of the plan. (#201): after the plan's last day, a
 // readiness declaration with a clinical hold on record is decided by the checks of the readiness restart and, when they pass, recorded with nothing
 // planned (readinessAfterPlan); with no hold on record it is the chronology HOLD as before.
 if(dateOnly){
  if(readinessOk&&postEnd){
   const f08=readableF08(f08Carried,{athleteId:program.athleteId,at:Date.parse(asOf)});
   const holds=[...(input?.referenceState?.pending?.status==='CLINICAL_HUMAN_REQUIRED'?[{kind:'CONTINUATION',eventId:input.referenceState.pending.eventId??null,eventKind:input.referenceState.pending.eventKind??null,asOf:input.referenceState.asOf??null}]:[]),
    ...(kept?.groups??[]).filter(g=>g.clinicalCause&&!g.applied).map(g=>({kind:'EPISODE',identity:g.identity,start:g.live.i.startDate??null,end:g.live.i.endDate??null,days:Number.isInteger(g.live.i.days)?g.live.i.days:null}))];
   for(const h of standingHolds(f08).holds)if(!holds.some(x=>x.eventId===h.eventId))holds.push({kind:'RECORD',eventId:h.eventId,asOf:h.declaredAt});
   if(holds.length){const d=readinessAfterPlan({program,review,asOf,asOfLocal,f08,programmedSports,fullLedger:Array.isArray(review.actualLedger)?review.actualLedger:[]},holds);
    if(d.status==='KEEP'&&d.recordFact)return finish('KEEP',d.action,d.reason,{readinessRestart:d.readinessRestart,actualLedger:[...(recordedFacts()??[...clone(input.actualLedger??[]),...(declared?[declared]:[])]),clone(d.recordFact)],counterfactuals:d.counterfactuals});
    return finish(d.status??d.action,d.action,d.reason,recordedOr({missingInputs:d.missingInputs??[],...(d.guidance?{guidance:d.guidance,warningSigns:d.warningSigns}:{})}));}
  }
  const c=readinessOk?null:clinicalRoute(kind,review);return c?finish(c.status,c.action,c.reason,recordedOr({})):dateHold();}
 let out=null;
 // Any malformed fact inside the review gives a status, never an exception (QRE-R6-10).
 try{
  // Causal provenance: only facts observed and reported by the decision clock count; the actual ledger is append-only.
  // R7-D Phase 3.1: the declared breaks the record holds are facts of their own kind, never execution reports; they travel with it unchanged.
  const priorLedger=Array.isArray(review.actualLedger)?clone(review.actualLedger.filter(o=>!isDeclaration(o)&&!isF08Fact(o))):[];
  // R7-C QE-R7C-10: the record notes when it first held each report (recordArrival), so a later decision knows which reports a review had.
  const n=normalizeObservations(review.observations??[],{incoming:true,athleteId:program.athleteId,asOf,prior:priorLedger,maximumAgeDays:36500,futureSkewSeconds:authority.policy.operational.learning.futureClockSkewSeconds,timezoneOffsetMinutes:tz,loadIncrements:{...authority.policy.operational.strength.smallestIncrement,SINGLE_IMPLEMENT:incrementFor(authority.policy.operational.strength,'SINGLE_IMPLEMENT'),MACHINE_STACK:incrementFor(authority.policy.operational.strength,'MACHINE_STACK')},recordArrival:true});
  const {bound,unbound}=bindObservations(program,n.accepted,authority.policy.operational.hybrid,authority.policy,options[READS_COMPLETION]),ledger=[...bound,...unbound];
  // Conflicted facts stay in the record but never count for gating counts, capacity or learning until corrected (QRE-R6-14).
  const usable=ledger.filter(o=>!o.conflicted),usableBound=bound.filter(o=>!o.conflicted);
  model=model??createLearningModel({athleteId:program.athleteId,purposeAllowed:consent,asOf,policy:authority.policy.operational.learning});
  if(allows(authority,'R6-PARTIAL-NOISY-LEARNING'))model=updateLearningModel(model,usableBound,{asOf,purposeAllowed:consent,timezoneOffsetMinutes:tz});
  const sk=skeletonOf(program,authority),ev=weekEvidence(program,w,asOfLocal,bound,n.quarantinedIdentities);
  const confirmations=loadConfirmationsOf(review.loadConfirmations);
  // The carried record is append-only: facts a correction replaced travel with it as inert history (R7-A).
  out={...base,updatedModel:model,actualLedger:[...ledger,...n.supersededRows,...clone(carriedAll),...clone(f08Carried),...(declared?[declared]:[])],provenance:{excluded:n.excluded,duplicates:n.duplicates,conflicts:n.conflicts,superseded:n.superseded,causalCutoff:n.causalCutoff},weekEvidence:ev,loadQuestions:[],inputHash:hash({programHash:program.hash,review:input})};
  // R7-D Phase 3.4: the declarations the record carries, which a re-read of a recorded return finds its separate breaks in (recordedStop). R7-D
  // Phase 3.5 (QRE2-P34-01): with this review's own row, so a re-read this review makes reads the restatement it carries.
  const ctx={program,sk,review,kind,w,week,asOf,asOfLocal,ev,f08:readableF08(f08Carried,{athleteId:program.athleteId,at:Date.parse(asOf)}),holds:{continuation:input?.referenceState?.pending?.status==='CLINICAL_HUMAN_REQUIRED'?{eventId:input.referenceState.pending.eventId??null,eventKind:input.referenceState.pending.eventKind??null,asOf:input.referenceState.asOf??null}:null,episodes:(kept?.groups??[]).filter(g=>g.clinicalCause&&!g.applied).map(g=>({identity:g.identity,start:g.live.i.startDate??null,end:g.live.i.endDate??null,days:Number.isInteger(g.live.i.days)?g.live.i.days:null}))},programmedSports,ledger:usable,fullLedger:ledger,quarantined:n.quarantinedIdentities,model,consent,authority,out,confirmations,completedRuns:completedRuns(program,usable),carried:declared?[...carried,declared]:carried,reads:options[READS_COMPLETION]};
  // R7-D Phase 3.1: the break the record holds, read by this decision as if this review stated it: the report that declared it names its
  // interruption (episode identity) and is recorded with the return that applies it.
  // V1CP Fix-Forward QRE-V1CPR-08 (RC-15): the clinical holds the record holds and no later readiness declaration released, whatever reference
  // state is sent: a declaration binds them too, so a hold on record can always be answered (DR-148 path 2).
  ctx.holds.record=standingHolds(ctx.f08).holds.map(o=>({eventId:o.eventId,asOf:o.declaredAt}));
  if(retained)ctx.declaredBy={eventId:retained.eventId,eventKind:retained.eventKind??null,declaredAt:retained.declaredAt};
  // V1CIB CF-OBS-1: the break the record holds and no return applied (kept while a clinical route stood), so the readiness restart that ends the route
  // applies it once, as that break's return, instead of a later review applying it again over the restart.
  if(read&&!read.own&&!read.applied)ctx.keptBreak={identity:read.identity};
  // R7-D Phase 3.2: separate breaks a return reads together (separateStop), the identity of the one it reads, and breaks it does not apply.
  if(kept?.separate){ctx.separate=kept.separate;ctx.keptEpisode=read.identity;}
  if(kept?.excluded?.length)ctx.notApplied=kept.excluded;
  // This week's own context (R7-A.1 C2), the one test of what is still ahead (C1) and the day of a return reported this week (C5).
  Object.assign(ctx,{skw:sk.at(w)??sk,ahead:aheadOf(ctx),returned:returnOf(program,w)});
 if(options[NO_CEILING]===true)ctx.noCeiling=true;
  // V1 Final Closure: the V1 scope (v1-index.mjs) and the changes custody withholds until the athlete confirms them (PCG-V1CIB-F01).
  if(options.scope===V1_SCOPE)ctx.v1=true;
  if(Array.isArray(options.withhold))ctx.withhold=options.withhold.filter(x=>WITHHOLDABLE.includes(x));
  // The start every decision plans from (PlanningView, state model): history from the evidence reducer, targets from the projection.
  ctx.base=planningBase(ctx);
  // A review's load confirmations are facts of its week, recorded on it so every later handler reads them as this review does (QE-R7A1-02).
  if(Object.keys(confirmations).length)ctx.program={...program,weeks:program.weeks.map((x,i)=>i!==w?x:{...x,adaptations:[...(x.adaptations??[]),adaptation(ctx,'LOAD_CONFIRMATIONS',{confirmations})]})};
  // The canonical factual state comes before any decision (residual authority closure, QE-R7ADA-01): evidence that moved this week's PlanningView
  // re-plans the sessions still ahead first, and the handler, whatever its kind, decides on that program.
  // R7-C SSCTR-SD-01: so do reports that answer the unreported training the run doses ahead depended on (factualReplan, gapAnsweredBy).
  const factual0=factualReplan(ctx),factual=factual0?.ask?factual0:graduationWithdrawal(factual0?.ctx??ctx)??factual0;
  // The clinical screen of the review's own handler (clinical-screen-first; its precedence over every question is applied below).
  const clinical=readinessOk?null:clinicalRoute(kind,review);
  // R7-C P3-02: unreported training the run doses still ahead depend on, read on the canonical factual state (heldByRunGap applies it below).
  const facts=factual?.ctx??ctx,gap=clinical?null:runGapInForce(facts);
  // R7-C SSCTR-SD-03: the reactive signal the pending question held (withReference) is re-evaluated with the answer. A plain weekly review of that
  // signal's week whose facts leave this week's run doses known decides as the held event decides, with its own handler and authority, on the
  // canonical factual state; the decision consumes it.
  const held=kind==='WEEKLY_REVIEW'&&!gap&&!factual?.ask?heldSignal(review.referenceState,w):null;
  // Training before the latest interruption that its return did not read is confirmed first (R7-A final I6); a return report decides it itself.
  const replayed=carried.find(r=>r.eventId===input.event.id&&utcTimestamp(r.declaredAt)),recordedOn=retained?localDate(retained.declaredAt,tz):declared?asOfLocal:replayed?localDate(replayed.declaredAt,tz):null;
  // R7-D Phase 3.2: with several breaks on record and not applied, the question about how they relate (or about a correction across a kept break)
  // comes first, after the clinical route only: no return dose and no other change is chosen before it is answered.
  const keptAsk=kept?.ask==='INTERRUPTION_RELATION'?relationAsk(kept,kind,tz):kept?.ask==='CORRECTION_ACROSS_KEPT_BREAK'?correctionAcrossAsk(kept,tz):null;
  // R7-D Phase 3.5 (QRE2-P34-01): a return report whose break only restates one the latest return read, with no break of its own on record, is
  // decided by the re-read the late-evidence check makes with it (staleReturn), else kept.
  const decide=c=>keptAsk||(restated&&!read&&kind==='RETURN_AFTER_PAUSE'?staleReturn(c)??restatedKeep(restated):null)||(kind!=='RETURN_AFTER_PAUSE'&&!readinessOk&&declaresBreak(review)&&breakCarrierAsk(kind,recordedOn))||(kind!=='RETURN_AFTER_PAUSE'&&!readinessOk&&staleReturn(c))||(held&&replayHeld(c,held))||withF08Checks(c,kind);
  // A question about block choices is a decision like any other (QE-R7B-R2-02; R7-A A5): it never drops the canonical factual state computed above. A
  // question the factual re-plan itself raises keeps precedence; otherwise the block-choice question carries the factual re-plan and any graduation
  // withdrawal (withFactualReplan), because the facts it follows stand whatever is still asked.
  // The clinical screen comes first (QE-R7B1-01; B0-C06 condition 8; SSCTR D08): the handler runs whatever block choice the review carries, and a
  // clinical route it takes is the decision, with no proposal (withFactualReplan), as in the same review without the choice.
  // So it comes before every nonclinical question (QE-R7B1-04): the clinical route the review's own handler screen takes is the decision before
  // R7-A's late-evidence question, the factual re-plan's own question and the return's report-identity question; the review's evidence is still
  // recorded (actualLedger) and the late evidence still asked about by a later review without a clinical signal or a pending clinical state.
  const choiceAsk=unknownChoices?{action:'ASK',reason:'Some choices are not recognised: a block choice is a ladder step, a main-lift change with its reason, or keeping or declining the harder session',missingInputs:['choices']}
   :blockChoices.length&&(kind!=='WEEKLY_REVIEW'||ev.pending)?{action:'ASK',reason:'Block choices are made in the weekly review of a block\'s last week, once its sessions are complete',missingInputs:['choices']}:null;
  const handled=clinical??(factual?.ask?null:decide(factual?.ctx??ctx));
  const decision0=clinical??factual?.ask??withFactualReplan(factual,handled.status==='CLINICAL_HUMAN_REQUIRED'?handled:choiceAsk??handled);
  const decided=blockChoices.length&&!choiceAsk&&!out.choicesHandled&&decision0.action!=='ASK'&&decision0.status!=='CLINICAL_HUMAN_REQUIRED'?withFactualReplan(factual,{action:'ASK',reason:'The block choices could not be applied in this review; they are made at the block boundary review',missingInputs:['choices']}):decision0;
  // R7-C P3-02: after the clinical screen, no decision keeps, validates or re-plans the run doses that depend on unreported training until the
  // athlete answers (heldByRunGap).
  const decision=gap?heldByRunGap(facts,gap,decided):decided;
  // V1CP F08: the fact a Situation 1 or 2 handler accepted joins the record only when its own decision stands (append-only).
  if(handled?.recordFact&&decision.action===handled.action&&(decision.proposal||handled.recordAlways))out.actualLedger.push(clone(handled.recordFact));
  // R7-C QE-R7C-01 (G01): the ceiling re-plan never travels with a question about unknown training. When the decision asks it, or keeps it beside
  // a change, that question decides alone, exactly as without the re-plan (no run dose is planned while it stands); the answer re-plans.
  // So does the recorded-answer re-plan (QE-R7C-07): its later weeks would read the sessions the question is about as not run.
  if((factual0?.origin==='CEILING'||factual0?.origin==='RECORDED')&&decision.question?.kind==='UNREPORTED_TRAINING')return evaluateProgram(program,input,{...options,[NO_CEILING]:true});
  // Load questions follow the decision's own gates, so they never contradict the adoption the transition made (SSCTR D44).
  out.loadQuestions=loggedLoadQuestions(program,sk,w,ev,{gates:decision.gates??null,confirmations:confirmationsOf(ctx),base:ctx.base});
  if(decision.proposal){
   // A factual re-plan of this week is validated with the handler's own change, from this week (residual authority closure).
   const from=Math.min(decision.proposal.decisions.at(-1)?.fromWeek??w,factual?.proposal?w:Infinity);
   const ahead=ctx.ahead,kept=new Map(program.weeks.flatMap(x=>x.sessions).filter(s=>!ahead(s)).map(s=>[s.id,hash(s.prescription)])),history=new Set(decision.proposal.weeks.flatMap(x=>x.sessions).filter(s=>kept.get(s.id)===hash(s.prescription)).map(s=>s.id));
   // Each week is validated under its own context (C2), and an event is never planned twice: at most one race still ahead (C5, C7).
   const races=decision.proposal.weeks.flatMap(x=>x.sessions).filter(s=>s.role==='RACE'&&s.prescription&&s.status!=='SKIPPED'&&ahead(s));
   const v=[...validateWeeks(skeletonOf(decision.proposal,authority),decision.proposal.weeks.filter(x=>x.index>=from),{history}),...immutabilityErrors(program,decision.proposal,asOfLocal,ahead),...(races.length>1?['duplicateRace:'+races.map(s=>s.id).join('+')]:[])];
   if(v.length)return finish('UNSUPPORTED','UNSUPPORTED','Counterfactual failed complete validation; no partial change is presented as valid',{...out,errors:v,counterfactuals:decision.counterfactuals??[]});
  }
  // Every event-week slot a decision newly fills with a stand-in or leaves out is disclosed with it, whichever decision re-planned it (QR7B1-04).
  const eventNote=decision.proposal?newEventStandIns(program,decision.proposal,ctx.ahead,decision.disclosures??[]):null;
  // V1CP Fix-Forward NB-2 (Founder D3; SSCTR-FF-Q2 (c), C-FF2-3, -4): whichever decision puts a race into a reduction, return or restart offers its
  // paths once, never blocking; the decision after which the race leaves them says the event rules plan it again.
  const raceNote=decision.proposal?raceScope(program,decision.proposal,ctx.ahead):null;
  const status=decision.status??(decision.proposal&&!decision.instantiationOnly?'MODIFY':decision.action==='ASK'?'ASK':'KEEP');
  return finish(status,decision.action,decision.reason,{...out,...(decision.readinessRestart?{readinessRestart:clone(decision.readinessRestart)}:{}),proposal:decision.proposal??null,disclosures:[...(decision.disclosures??[]),...(eventNote?[eventNote]:[]),...(raceNote?.disclosure?[raceNote.disclosure]:[])],offers:[...(decision.offers??[]),...(raceNote?.offer?[raceNote.offer]:[])],...(decision.guidance?{guidance:clone(decision.guidance)}:{}),...(decision.warningSigns?{warningSigns:clone(decision.warningSigns)}:{}),...(decision.unavailable?{unavailable:clone(decision.unavailable)}:{}),learnedPatterns:decision.learnedPatterns??null,substitutions:decision.substitutions??null,instantiationOnly:!!decision.instantiationOnly,gates:decision.gates??null,counterfactuals:decision.counterfactuals??[],horizons:decision.horizons??null,missingInputs:decision.missingInputs??[],question:decision.question??null,trace:{sourceProgramHash:program.hash,reviewHash:hash(input),policyHash:authority.policyHash,modelBeforeHash:review.athleteModel?.hash??null,modelAfterHash:model.hash,ledgerSize:ledger.length,authoritySplit:'Reusable boundaries constrain; coaching compares concrete feasible options',noCausalClaim:true},nextObservation:decision.nextObservation??'Record actual execution, effort if known and next-day function; the next step advances only on that evidence'});
 // V1 Core Safety & Lifecycle (QRE-P0-03): the answer names the error class, which is the same on every engine for the same fault, never the
 // engine's own message text (V8 and JavaScriptCore word it differently, and the reason is kept in the record of decisions).
 }catch(e){const cls=e?.constructor?.name??'Error';return finish('HOLD','HOLD','Malformed review facts ('+cls+'): nothing is decided on them',{...(out??{}),errors:['malformed:'+cls]});}
}
const dayOf=v=>typeof v==='string'&&isoDay(v.slice(0,10))?v.slice(0,10):null;
/** NB-2 (SSCTR-FF-Q2 (c), C-FF2-4): the race still ahead entering the athlete's own-event scope with this proposal (its three paths offered once, the
 * default being to keep it as the athlete's own event) or leaving it (the event rules plan it again); null otherwise. */
function raceScope(program,proposal,ahead){
 const row=p=>p.weeks.flatMap(x=>x.sessions).find(s=>s.role==='RACE'&&s.status!=='SKIPPED'&&ahead(s))??null,before=row(program),after=row(proposal);if(!after)return null;
 if(after.ownEvent&&!before?.ownEvent)return {offer:{id:'RACE_DURING_RETURN',type:'RACE_PATHS',blocking:false,raceSessionId:after.id,raceDate:after.date,coachRecommendation:after.coachRecommendation,paths:[{id:'KEEP_AS_OWN_EVENT',default:true,detail:'Keep it as your own event: nothing to answer; taking part is your decision, and the coach plans that day as your return allows'},{id:'MOVE',via:'EVENT_DATE_CHANGE',detail:'Move it to another date'},{id:'REMOVE',via:'GOAL_CHANGE',detail:'Remove it from your plan'}],detail:`Your race on ${after.date} falls inside your reduction or return: it stays on your calendar as your own event; the coach plans no racing effort for it`}};
 if(before?.ownEvent&&!after.ownEvent)return {disclosure:{id:'RACE_BACK_TO_EVENT_RULES',blocking:false,informational:true,raceSessionId:after.id,detail:`Your return is complete before your race on ${after.date}: the event rules plan the race again`}};
 return null;
}
// ---------- handlers ----------
/** End-of-week (or any) review: the next week's steps are gated by this week's evidence. */
function weeklyReview(ctx,{extraReason=null,systemicSignal=false,mustPropose=false}={}){
 const {program,sk,w,ev,ledger,asOf}=ctx;
 if(w+1>=program.weeks.length)return {action:'KEEP',reason:'Final week of the horizon; record outcomes for the next program',counterfactuals:[counter('KEEP','KEEP',true,'No further planned week')]};
 const systemic=systemicSignal||systemicOf(ctx);
 // An athlete-specific pattern is learning: without learning consent it never changes the plan (QRE-R6-16).
 if(!ev.pending&&ctx.consent===true&&!ctx.withhold?.includes('LEARNED_REARRANGEMENT')&&allows(ctx.authority,'R6-PARTIAL-NOISY-LEARNING')&&allows(ctx.authority,'R6-HYBRID-ARRANGEMENT')){
  const patterns=learnedInterference(ledger,asOf);
  if(patterns.length){
   const athleteSeverity=Object.fromEntries(patterns.map(x=>[x.cause,'HIGH']));
   const r=rebuild(ctx,{reason:'Learned athlete-specific pattern: '+patterns.map(x=>`${x.adverseWith} adverse key runs after "${x.cause.toLowerCase()}", ${x.compatibleWithout} compatible without it`).join('; ')+'. The arrangement changes for future weeks at the same doses (association, not causation).',action:'LEARNED_REARRANGEMENT',athleteSeverity});
   if(r.proposal&&hash(r.proposal.arrangementSessions)!==hash(program.arrangementSessions))return {...r,learnedPatterns:[...patterns,...(r.learnedPatterns??[])]};
  }
 }
 // Mid-week the week continues as planned: evidence about an earlier week that moved this week's PlanningView has already re-planned the sessions
 // still ahead before any handler decides (factualReplan).
 if(ev.pending)return {action:'KEEP',reason:(extraReason?extraReason+'; ':'')+'next-week steps are gated when this week’s remaining sessions are complete',counterfactuals:[counter('KEEP','KEEP',true,'Smallest effective decision mid-week',{selected:true}),counter('EARLY_GATE','HOLD_NEXT_STEP',false,'Gating before the week ends would treat future sessions as missed')]};
 const {gates:populationGates,reasons}=weeklyGates(program,sk,w,ev,ledger,asOf,{systemic,base:ctx.base});
 // R7-B block boundary (B0-C01, B0-C06, B0-C07): graduation, ladder offers, MAIN changes with a recorded reason and the block summary, all on
 // executed evidence at the boundary of a development block; accepted changes re-plan from next week through the context (the evidence reducer
 // replays them). Nothing changes on the calendar alone.
 const boundary=blockBoundary(ctx,populationGates);
 if(boundary.ask)return boundary.ask;
 if(boundary.changes){const r=rebuild(ctx,{canonical:boundary.changes,fromWeek:w+1,reason:boundary.reason,action:boundary.action});return r.proposal?{...r,offers:boundary.offers,disclosures:[...(r.disclosures??[]),...boundary.disclosures]}:r;}
 const rebased=rebasedNext(program,w),skn=sk.at(w+1)??sk;
 // A dimension with no executed session this week has no gate: it holds, it never counts as executed (QRE-R6-04). The review's rule applies to
 // the start this decision plans from (PlanningView, state model), never to a stored projection's history-defined atoms.
 const nextState=rebased?{runState:clone(rebased.run),strengthState:clone(rebased.strength)}:evidenceStart(ctx,{week:program.weeks[w],start:ctx.base},skn,{gates:populationGates});
 // R7-C G02: a learned maintenance of the long run (evidenceStart) is recorded as the long run's gate, so the record names what the dose follows.
 const learned=nextState.learned??null,gates=learned?{...populationGates,LONG:'HOLD'}:populationGates;
 if(learned)reasons.push({key:'LONG',gate:'HOLD',why:learned.reason});
 const logs=loggedLoads(ev,confirmationsOf(ctx)),allAdvance=Object.values(gates).every(g=>g==='ADVANCE');
 // A return's re-base stays next week's start, with its authority; otherwise the review's evidence sets it (R7-A.1 C3; WEEK_EVIDENCE).
 const projected=composeWeeks(ctx,program,{fromWeek:w+1,start:nextState,startAuthority:rebased?program.weeks[w+1].startAuthority:anchoredStart(WEEK_START.WEEK_EVIDENCE,{eventId:ctx.review.event.id,asOf})});
 if(projected.ask)return askOf(projected);
 const changed=changedSessions(program,projected);
 // An unconfirmed establishment load lives only in the state: a new or changed pending value needs a proposal to reach the next review (SSCTR D45).
 const pending=Object.keys(logs).filter(id=>Number.isFinite(nextState.strengthState.exercises[id]?.pendingLoad)),pendingMoved=pending.some(id=>nextState.strengthState.exercises[id].pendingLoad!==program.stateTrace[w+1]?.strength?.exercises?.[id]?.pendingLoad);
 const keepOk=!mustPropose&&(allAdvance||!!rebased)&&!changed&&!pendingMoved,knownChanged=allAdvance&&changed>0&&knownLoadsChanged(program,projected,w+1);
 // R7-C G01 (C15): a week executed as planned whose next runs differ from the plan is a re-base, never an instantiation: keeping the label
 // would report the plan's earlier projection as standing. Its reason names only the facts that hold (rebaseReason, R7-C P3-03).
 const runRebased=allAdvance&&!rebased&&changed>0&&runsChanged(program,projected,w+1);
 const keep=counter('KEEP','KEEP',keepOk,keepOk?'Every gated session executed without adverse signal: the planned next step stands':allAdvance?'Logged loads differ from the planned loads or placeholders; keeping them would ignore executed evidence':'Planned next step would advance work that was not executed or tolerated as planned',{h3Loss:0,changeCount:0,order:0});
 const gated=counter('GATED_NEXT_STEP',allAdvance?(knownChanged?'ADOPT_LOGGED_LOADS':Object.keys(logs).length?'INSTANTIATE_LOGGED_LOADS':'KEEP'):'HOLD_OR_REGRESS_NEXT_STEP',true,'Smallest valid change: repeat or step back only the affected session types; everything else proceeds',{changeCount:changed,order:1,gates});
 const replan=counter('REBASE_BLOCK','LARGER_REPLAN',systemic&&Object.values(gates).filter(g=>g==='REGRESS').length>=2,'A wider rebase is justified only by repeated converging adverse evidence',{changeCount:changed+3,order:2});
 if(keepOk)return {action:'KEEP',offers:boundary.offers,disclosures:boundary.disclosures,reason:extraReason??(rebased&&!allAdvance?'The return reported this week already plans next week; this review keeps it':'Executed as planned without adverse signal; the planned progression step stands'),gates,counterfactuals:[{...keep,selected:true},{...gated,admissible:false,reason:'No difference from the plan'},replan],nextObservation:'Execute next week as planned; record actual minutes, sets, reps, loads, effort and next-day function'};
 const action=allAdvance&&!runRebased?(knownChanged?'ADOPT_LOGGED_LOADS':'INSTANTIATE_LOGGED_LOADS'):'GATED_NEXT_STEP';
 const decision={eventId:ctx.review.event.id,asOf,action,fromWeek:w+1,gates,reasons,horizonsConsidered:HORIZONS};
 const proposal=finishProposal(program,sk,projected,decision);
 const horizons=horizonSummary(sk,program,proposal,{w,changed});
 gated.selected=true;
 const wait=pending.length?`first logged loads wait for confirmation before they become numbers (${pending.join(', ')})`:null,instantiated=Object.keys(logs).some(id=>Number.isFinite(logs[id].load)&&!pending.includes(id));
 const why=extraReason??(runRebased?rebaseReason(ctx,projected):action==='ADOPT_LOGGED_LOADS'?'Executed loads differ from the planned known loads; the plan continues from what was lifted, one step at a time':action==='INSTANTIATE_LOGGED_LOADS'?(instantiated||!wait?'Logged loads replace planned placeholders; the progression rule is unchanged':'The progression rule is unchanged'):'Next week repeats or steps back only where this week’s evidence requires it; no debt, no compensation');
 const said=[why,wait,learned?.reason].filter(Boolean).join('; ');
 return {action,offers:boundary.offers,disclosures:boundary.disclosures,instantiationOnly:allAdvance&&!knownChanged&&!runRebased,reason:said,proposal,gates,horizons,counterfactuals:[{...keep,whyLost:keep.admissible?null:keep.reason},gated,replan],...(learned?{learnedPatterns:[learned.pattern]}:{})};
}
// ---------- R7-B: block boundary and reason-based substitution ----------
const DEV_FAMILIES=['BUILD','DEVELOPMENT','NEXT_BLOCK'];
/** The executed continuous running minutes and days of a week's easy and long runs, from the completed-work ledger (walks excluded). */
function runningMinutes(ctx,rows){
 const by=new Map();for(const r of rows){const o=ctx.ledger.filter(x=>x.sessionId===r.sessionId).at(-1),m=Number(o?.actual?.minutes);if(Number.isFinite(m)&&m>0)by.set(r.date,(by.get(r.date)??0)+m);}
 return {minutes:[...by.values()].reduce((n,x)=>n+x,0),days:by.size};
}
/**
 * B0-C01 graduation evidence for week k: a non-establishment week that started in EASY mode, every easy and long run completed and reported, no
 * adverse or conflicting run report, the weekly rule's EASY and LONG gates ADVANCE or EARNED, and at least the EASY_CURRENT boundary of executed
 * continuous running (RUN_CLASS_THRESHOLDS: 60 minutes on 2 days). A week without that complete evidence has no gating review (R18).
 */
function graduationWeek(ctx,k){
 const {program,sk}=ctx,T=RUN_CLASS_THRESHOLDS;
 if(k<0)return {week:k,ok:false,why:'NO_WEEK'};
 if(program.phases.phases[k]==='ESTABLISHMENT')return {week:k,ok:false,why:'ESTABLISHMENT_WEEK'};
 const start=k===ctx.w?ctx.base:program.stateTrace[k];if(start?.run?.mode!=='EASY')return {week:k,ok:false,why:'NOT_EASY_MODE'};
 const ev=weekEvidence(program,k,ctx.asOfLocal,ctx.ledger,ctx.quarantined??[]),run=ev.rows.filter(r=>r.sport==='RUN'),running=run.filter(r=>['EASY','LONG'].includes(r.role));
 if(!running.length||running.some(r=>r.status!=='COMPLETED'))return {week:k,ok:false,why:'NOT_ALL_REPORTED'};
 // Any adverse or conflicted report of the week, whichever sport, disqualifies it (the stricter reading of B0-C01 c3; declared R7B-DECL-02).
 if(ev.rows.some(r=>['ADVERSE','CONFLICTING'].includes(r.kind)||r.status==='CONFLICTED'))return {week:k,ok:false,why:'ADVERSE_OR_CONFLICTED'};
 const {gates}=weeklyGates(program,sk.at(k)??sk,k,ev,ctx.ledger,ctx.asOf,{base:start});
 if(['EASY','LONG'].some(key=>running.some(r=>r.role===key)&&!['ADVANCE','EARNED'].includes(gates[key])))return {week:k,ok:false,why:'GATE_NOT_ADVANCE'};
 const m=runningMinutes(ctx,running);
 return {week:k,ok:m.minutes>=T.easyLowWeeklyMinutesBelow&&m.days>=T.easyLowRunDaysBelow,why:m.minutes>=T.easyLowWeeklyMinutesBelow&&m.days>=T.easyLowRunDaysBelow?'QUALIFIES':'BELOW_RUNNING_THRESHOLD',...m};
}
const choicesOf=review=>(Array.isArray(review?.choices)?review.choices:[]).filter(c=>c&&typeof c==='object');
/**
 * The boundary of a development block (the reviewed week ends one): graduation (B0-C01), skill-ladder offers and accepted steps (B0-C07), MAIN
 * changes with a recorded reason (B0-C06) and the block summary. Returns the context change to apply from next week, if any.
 */
function blockBoundary(ctx,gates){
 const {program,sk,w,review}=ctx,rep=sk.repertoire,P=program.phases.phases,next=P[w+1],out={offers:[],disclosures:[]};
 const boundary=next!==undefined&&program.blocks.some(b=>DEV_FAMILIES.includes(b.family)&&b.endWeekExclusive===w+1);
 const choices=choicesOf(review);ctx.out.choicesHandled=true;
 if(!boundary){if(choices.some(c=>['LADDER_STEP','MAIN_CHANGE'].includes(c.type)))return {ask:{action:'ASK',reason:'Exercise changes for a block are made at a block boundary review; this week does not end a block',missingInputs:['choices']}};return out;}
 const c=program.canonical,goal=program.goal,cap=program.capability,base=ctx.base,returning=Object.values(base?.strength?.exercises??{}).some(e=>Number.isInteger(e.returnStep))||base?.run?.mode==='RETURN';
 const nextDeferred=ROTATION_DEFERRED_PHASES.includes(next)||!DEV_FAMILIES.includes(next)&&next!=='CONSOLIDATION';
 let graduation=null;const selections=[],reached=[],invalid=[],notes=[];
 // B0-C01: graduation of a WALK_JOG-, RESTART- or EASY_LOW-started athlete, from executed evidence only, under every R6 quality gate.
 const candidate=allowsCandidate(rep,'B0-C01')&&['WALK_JOG','RESTART','EASY_LOW'].includes(cap.run.class)&&!c.athlete.runGraduation&&['RACE','PERFORMANCE'].includes(goal.run.kind)&&c.schedule.runDays.length>=3&&allows(ctx.authority,'R6-RUN-QUALITY')&&DEV_FAMILIES.includes(next)&&base?.run?.mode==='EASY'&&!base.run.qualityRunner;
 if(candidate){
  const ending=program.blocks.find(b=>DEV_FAMILIES.includes(b.family)&&b.endWeekExclusive===w+1);
  // Walk/jog and restart starters: the qualifying weeks lie in a block executed entirely in EASY mode after the exit.
  const wholeEasy=!['WALK_JOG','RESTART'].includes(cap.run.class)||[...Array(w+1-ending.startWeek).keys()].map(i=>ending.startWeek+i).every(k=>(k===w?base:program.stateTrace[k])?.run?.mode==='EASY');
  const weeks=[graduationWeek(ctx,w-1),graduationWeek(ctx,w)],declined=choices.some(x=>x.offer==='RUN_QUALITY_GRADUATION'&&String(x.decision).toUpperCase()==='DECLINE');
  if(wholeEasy&&weeks.every(x=>x.ok)){
   if(declined)out.disclosures.push({id:'RUN_QUALITY_GRADUATION_DECLINED',blocking:false,informational:true,detail:'You kept easy running; the harder session can be offered again at the next block review',basis:'B0-C01'});
   else{graduation={fromWeek:w+1,decidedBy:review.event.id,asOf:ctx.asOf,qualifyingWeeks:weeks.map(({week,minutes,days})=>({week,minutes,days})),basis:'B0-C01'};out.disclosures.push({id:'RUN_QUALITY_INTRODUCED',blocking:false,detail:'Your last two weeks of running went well, so one harder threshold session a week starts next week at its first step and by feel (talk test about 6–7 of 10); the first one is a calibration with no pace target. In that week the other runs stay as they were. An easy run of the usual length is an equal alternative you can keep without penalty',options:['Keep the new session','Keep easy runs (no penalty; offered again at the next block review)'],basis:'B0-C01'});}
  }else if(['WALK_JOG','RESTART','EASY_LOW'].includes(cap.run.class))out.disclosures.push({id:'RUN_QUALITY_NOT_YET',blocking:false,informational:true,weeks:weeks.map(({week,why,minutes,days})=>({week,why,minutes:minutes??null,days:days??null})),blockEntirelyEasy:wholeEasy,detail:'A harder session is introduced only after two complete weeks of easy running reach about an hour on at least two days without an adverse response, in a block run entirely as easy running',basis:'B0-C01'});
 }
 // B0-C07: one ladder step per configuration, offered (never applied) after final exposures ADVANCE or EARNED; never in deferred phases or returns.
 const inUse=new Map();for(const s of program.weeks[w].sessions)for(const e of s.prescription?.exercises??[])if(e.role!=='PRACTICE')inUse.set(e.id,e.role);
 const pref=c.athlete.strengthPreferences.rotation,available=new Set([...(sk.equipmentForDate?.(program.weeks[w+1]?.startDate??program.weeks[w].startDate)??c.athlete.equipment),'BODYWEIGHT']);
 const horizontalPushKept=to=>[...inUse].some(([id])=>configurationOf(id)?.subpattern==='HORIZONTAL_PUSH'&&id!==to);
 // A configuration set aside for a stated reason is never offered or chosen again (QE-R7B-07).
 const asideIds=new Set((c.athlete.strengthSelections??[]).filter(x=>x.setAside!==false&&['SKILL_MISMATCH','NONCLINICAL_DISCOMFORT_OR_PREFERENCE'].includes(x.reason)).map(x=>x.from));
 const stepOk=(x,y,role)=>{const e=configurationOf(y);return !!e&&!asideIds.has(y)&&admitted(e,rep)&&e.roles.includes(role)&&e.equipment.every(q=>available.has(q))&&!inUse.has(y)&&ladderNext(x).includes(y)&&(!ladderChangesSubpattern(x,y)||configurationOf(x)?.pattern!=='PUSH'||horizontalPushKept(x));};
 const ladderOpen=allowsCandidate(rep,'B0-C07')&&!nextDeferred&&!returning;
 if(ladderOpen&&pref!=='FIXED')for(const [x,role] of inUse)if(['ADVANCE','EARNED'].includes(gates[x]))for(const y of ladderNext(x))if(stepOk(x,y,role))out.offers.push({id:'LADDER_STEP',type:'LADDER_STEP',from:x,to:y,role,detail:`Next step on your skill ladder: ${y} instead of ${x}, from next week; it starts with effort-guided establishment from the lightest load (the empty bar for barbell lifts), technique first; you can always step back`,basis:'B0-C07'});
 const MAIN_REASONS=['DELIBERATE_BLOCK_TRANSITION','EQUIPMENT_CHANGE','ATHLETE_PREFERENCE'],PURPOSES=['PHASE','GOAL_SPECIFICITY','EQUIPMENT','TECHNIQUE'];
 const familiar=new Set((c.athlete.knownExercises??[]).filter(k=>k.familiar!==false).map(k=>k.id)),ladder=new Set([...(c.athlete.ladderReached??[])]),maxSkill=['NONE','NOVICE'].includes(c.athlete.strengthExperience)?0:1;
 const skillOk=e=>familiar.has(e.id)||ladder.has(e.id)||skillRank(e.skill)<=maxSkill;
 // One change per exercise per boundary, whatever the order of the choices (QE-R7B-06): two changes of one exercise are asked, none applied.
 const count=new Map();for(const ch of choices)if(['LADDER_STEP','MAIN_CHANGE'].includes(ch.type))count.set(ch.from,(count.get(ch.from)??0)+1);
 const twice=[...count].filter(([,n])=>n>1).map(([id])=>id);
 if(twice.length)return {ask:{action:'ASK',reason:'One change per exercise at a block boundary: choose either a ladder step or a main-lift change for '+twice.join(', '),missingInputs:['choices'],invalidChoices:choices.filter(ch=>twice.includes(ch.from)).map(choice=>({choice,why:'More than one change of the same exercise'}))}};
 for(const ch of choices){
  if(ch.type==='LADDER_STEP'){
   const role=inUse.get(ch.from);
   if(selections.some(x=>x.from===ch.from)){invalid.push({choice:ch,why:'One ladder step per exercise per block boundary'});continue;}
   if(!ladderOpen||!role||!['ADVANCE','EARNED'].includes(gates[ch.from])||!stepOk(ch.from,ch.to,role)){invalid.push({choice:ch,why:!ladderOpen?'Ladder steps are not offered in this phase or during a return':!role?'The exercise is not in use':!['ADVANCE','EARNED'].includes(gates[ch.from])?'The exercise did not end the block progressing':'Not the next step on its ladder, or not available'});continue;}
   selections.push({from:ch.from,to:ch.to,reason:'SKILL_PROGRESSION',fromWeek:w+1,decidedBy:review.event.id,slots:slotsInUse(ctx.skw,w,ctx.base.strength,ch.from)});reached.push(ch.to);
  }else if(ch.type==='MAIN_CHANGE'){
   const from=configurationOf(ch.from),to=configurationOf(ch.to),reason=String(ch.reason??'').toUpperCase(),purpose=ch.purpose==null?null:String(ch.purpose).toUpperCase();
   const why=!allowsCandidate(rep,'B0-C06')?'MAIN changes at a block boundary are not available':nextDeferred||returning?'No MAIN change in this phase or during a return':inUse.get(ch.from)!=='MAIN'?'The exercise is not a main lift in use':!to||to.id===from?.id||to.pattern!==from.pattern||!to.primary.some(m=>from.primary.includes(m))||!to.roles.includes('MAIN')?'The new main lift must fill the same slot pattern and share a primary muscle':asideIds.has(to.id)?'An exercise set aside for a stated reason is not chosen again':!admitted(to,rep)||!skillOk(to)||!to.equipment.every(q=>available.has(q))?'The new main lift is not admissible (skill or equipment)':!MAIN_REASONS.includes(reason)?'A main lift changes only with a recorded reason':reason==='DELIBERATE_BLOCK_TRANSITION'&&!PURPOSES.includes(purpose)?'A deliberate block transition states its training purpose (phase, goal specificity, equipment or technique), never variety alone':null;
   if(why){invalid.push({choice:ch,why});continue;}
   selections.push({from:from.id,to:to.id,reason,purpose,fromWeek:w+1,decidedBy:review.event.id});
   if(goal.strength.kind==='STRENGTH')notes.push({id:'MAIN_CHANGE_LOAD_RESTARTS',blocking:false,informational:true,detail:`${to.id} replaces ${from.id}: its load starts again by effort, so progress is shown by block and by effort, not by the old lift's numbers`,basis:'B0-C06'});
  }
 }
 if(invalid.length)return {ask:{action:'ASK',reason:'Some block choices cannot be applied: '+invalid.map(x=>x.why).join('; '),missingInputs:['choices'],invalidChoices:invalid}};
 // The block summary: which doses moved across the block and which held through it (information only; no plateau threshold, LATER.STR.STAGNATION_RULE).
 const ending=program.blocks.find(b=>DEV_FAMILIES.includes(b.family)&&b.endWeekExclusive===w+1),first=program.stateTrace[ending.startWeek];
 if(first&&base){const held=[],moved=[];for(const [id,e] of Object.entries(base.strength?.exercises??{})){const f0=first.strength?.exercises?.[id];if(!f0||!inUse.has(id))continue;(f0.load===e.load&&f0.reps===e.reps&&(f0.sets??null)===(e.sets??null)?held:moved).push(id);}
  for(const k of ['long','easy','qualityStep']){const a=first.run?.[k],b=base.run?.[k];if(Number.isFinite(a)&&Number.isFinite(b))(a===b?held:moved).push('run.'+k);}
  out.disclosures.push({id:'BLOCK_REVIEW',blocking:false,informational:true,block:ending.id,moved,held,detail:held.length?'Some doses held through the whole block; that can be the right dose. At a block boundary a main lift can change for a stated reason, or an exercise can step back on its ladder':'Every dose moved during the block',options:['Keep the plan','Change a main lift with a reason','Step back on a skill ladder']});}
 out.disclosures.push(...notes);
 // V1CP P4 (SSCTR-V1CP Q09): the coach profile's advice on the harder options (graduation, ladder steps); the athlete decides, the offer stays
 // evidence-gated as today and declining is never penalized or pressured (DR-125). The balanced coach gives no advice field.
 const advice={CONSERVATIVE:'KEEP_BUILDING',DEMANDING:'ACCEPT'}[profileOf(c)]??null;
 if(advice){for(const o of out.offers)if(o.type==='LADDER_STEP')o.recommendation=advice;for(const d of out.disclosures)if(d.id==='RUN_QUALITY_INTRODUCED')d.recommendation=advice;}
 if(!graduation&&!selections.length)return out;
 out.changes=x=>({...x,athlete:{...x.athlete,...(graduation?{runGraduation:graduation}:{}),...(selections.length?{strengthSelections:[...(x.athlete.strengthSelections??[]),...selections],ladderReached:[...new Set([...(x.athlete.ladderReached??[]),...reached])]}:{})}});
 out.action=graduation&&selections.length?'BLOCK_BOUNDARY_CHANGES':graduation?'RUN_QUALITY_GRADUATION':'BLOCK_EXERCISE_CHANGES';
 out.reason=[graduation?'Two complete weeks of easy running met the graduation evidence: the threshold ladder starts next week at its first step':null,selections.length?'Block-boundary exercise changes recorded with their reasons: '+selections.map(x=>x.from+' → '+x.to+' ('+x.reason.toLowerCase().replace(/_/g,' ')+')').join(', '):null].filter(Boolean).join('; ');
 return out;
}
/**
 * The handlers' two clinical screens (B0-C06 condition 8; SSCTR D08), each shared by its handler and by the decision step's clinical precedence
 * (QE-R7B1-04), so the two never read a report differently. A substitution report that names its exercise routes to a human on pain, injury or a
 * free text the interruption screen reads as clinical; a return report on its interruption-reason screen. No other reading is added.
 */
const substitutionOf=review=>review.substitution&&typeof review.substitution==='object'?review.substitution:null;
function substitutionClinical(sub){
 const text=typeof sub.text==='string'?sub.text:'',screen=text?screenInterruptionReason({reason:text,reasonCategory:null,nonclinical:null,clinicalReason:null}):null;
 return screen?.status==='CLINICAL'||isYes(sub.pain)||isYes(sub.injury)?{action:'CLINICAL_HUMAN_REQUIRED',status:'CLINICAL_HUMAN_REQUIRED',reason:'Pain, injury, illness or a functional limitation with '+sub.exerciseId+' routes to qualified human assessment; no exercise is substituted as a remedy',scope:{exerciseId:sub.exerciseId}}:null;
}
const interruptionOf=review=>review.interruption&&typeof review.interruption==='object'&&!Array.isArray(review.interruption)?review.interruption:{};
function interruptionScreen(i){
 const screen=screenInterruptionReason({reason:i.reason,reasonCategory:i.reasonCategory,nonclinical:i.nonclinical??null,clinicalReason:i.clinicalReason??null});
 return {screen,clinical:screen.status==='CLINICAL'?{action:'CLINICAL_HUMAN_REQUIRED',status:'CLINICAL_HUMAN_REQUIRED',reason:'The interruption reason is clinical or possibly clinical'+(screen.matched.length?' ('+screen.matched.join(', ')+')':'')+': qualified assessment is needed; no nonclinical return recipe',screen}:null};
}
/** R7-D DX-02: whether a review declares an interruption (an object with at least one field), whatever event carries it. */
function declaresBreak(review){const i=review?.interruption;return !!i&&typeof i==='object'&&!Array.isArray(i)&&Object.keys(i).length>0;}
// ---------- R7-D Phase 3.1: a declared break is a fact (QE-R7D-P3-01, P3-F01; Founder D1-D3: fact retention is not decision application) ----------
/** The record row of a declared break: the interruption as the review stated it, the report that stated it and when (its clock). */
export const INTERRUPTION_DECLARED='INTERRUPTION_DECLARED';
const isDeclaration=o=>!!o&&typeof o==='object'&&!Array.isArray(o)&&o.fact===INTERRUPTION_DECLARED;
/** A declared break that states a fact (at least one field with a value); a template of empty fields states none and stays its own review's
 * question (DX-02, O-6). */
const statesBreak=review=>declaresBreak(review)&&Object.values(review.interruption).some(v=>v!==null&&v!==undefined);
/** The row this review adds to the record: none when it states no break, when the break it states begins after it (a plan, not an observed
 * stop; its own review asks about it), or when the record already holds this report's declaration (a replay of the same report; the record is
 * append-only and the first row recorded stands). */
function newDeclaration(program,review,asOf,carried){
 if(!statesBreak(review)||carried.some(r=>r.eventId===review.event.id))return null;
 const i=clone(review.interruption),startedAt=utcTimestamp(i.startedAt);
 if(isoDay(i.startDate)&&i.startDate>localDate(asOf,program.timezoneOffsetMinutes??0)||startedAt&&Date.parse(startedAt)>Date.parse(asOf))return null;
 return {fact:INTERRUPTION_DECLARED,eventId:review.event.id,eventKind:KIND_ALIASES[review.event.kind]??review.event.kind??null,athleteId:program.athleteId,declaredAt:asOf,interruption:i,inputHash:hash(i),provenance:{firstRecordedAt:asOf}};
}
/** A record row this decision reads: this athlete's, with a clock no later than the decision's, and facts that match their own hash. */
const readableDeclaration=(program,r,at)=>r.athleteId===program.athleteId&&typeof r.eventId==='string'&&!!utcTimestamp(r.declaredAt)&&Date.parse(r.declaredAt)<=at&&!!r.interruption&&typeof r.interruption==='object'&&!Array.isArray(r.interruption)&&r.inputHash===hash(r.interruption);
// ---------- R7-D Phase 3.2: several declared breaks not applied (SSCTR-P31-F02; Founder 2026-11-02: no last-write-wins over unresolved facts) ----------
/** The facts of an interruption report apart from its name: two reports with the same facts are one declaration. */
const factsKey=i=>{const {episodeId,...x}=i;return hash(x);};
/** The name a report gives its interruption (interruption.episodeId, the existing correction mechanism), or null. */
const nameOf=i=>typeof i?.episodeId==='string'&&i.episodeId.trim()!==''&&i.episodeId.length<=200?i.episodeId:null;
/**
 * The breaks on record that no return has applied (a return applies every break declared by its clock), with the break this review states, read
 * as interruptions by the existing episode semantics (R7-A final §3): a report belongs to the interruption it names (interruption.episodeId: its
 * identity, or the event id of one of its reports), and two reports with the same facts apart from the name are one declaration (an exact
 * replay). Nothing else joins two reports: dates that touch, overlap or are equal never do (I9; Founder F02 §1). Each interruption has its
 * identity (the latest name its reports give it, else its first report's event id), its reports in order, the one in force (`live`, the latest:
 * a correction is a newer report), whether a report named it (`named`), and whether its name is a recorded return's (`applied`: a correction of
 * a break already applied, or the replay of a report a return already applied).
 * Read by the decision:
 * - one interruption: it is the break the review reads, exactly as R7-D Phase 3.1 reads its latest declaration;
 * - several: none replaces another. Every one is screened clinically first (the review reads a clinical one when there is one). Each later one
 *   must say how it relates to the earlier ones, by its name (a correction of an applied break, or the replay of an applied report, names its
 *   break): until it does, the relation is asked (INTERRUPTION_RELATION) and no return dose is chosen. A correction of an applied break waits
 *   while a break not applied is on record (B4 read over declarations: asked when this review states it, otherwise not read and recorded so).
 *   Two or more breaks not applied, each later one named, are separate breaks: the return reads them together (separateStop), and the review
 *   reads the latest-ending one.
 * Null when there is nothing to read, when this review states a template (its own question) or a break that begins after it (a plan).
 */
function keptBreaks(program,carried,asOf,input,declared){
 const states=statesBreak(input),at=Date.parse(asOf),tz=program.timezoneOffsetMinutes??0;
 if(declaresBreak(input)&&!states||states&&typeof input.event?.id!=='string')return null;
 const applied=r=>program.decisions.some(d=>d.action==='REESTABLISH'&&Date.parse(d.asOf)>=Date.parse(r.declaredAt));
 const readable=carried.filter(r=>readableDeclaration(program,r,at)),replay=states&&!declared?readable.find(r=>r.eventId===input.event?.id)??null:null;
 if(states&&!declared&&!replay)return null;
 // R7-D Phase 3.5 (QRE2-P34-01): the reports of a break the latest return read whose newest report restates it (restatedReports) are that break's
 // reports, read by a re-read of that return (recordedStop); none is a break to apply.
 const consumed=restatedReports(program,declared?[...readable,declared]:readable,at);
 const reports=readable.filter(r=>!applied(r)&&!consumed.has(r.eventId)).map(r=>({eventId:r.eventId,declaredAt:r.declaredAt,i:r.interruption,row:r})).sort((a,b)=>Date.parse(a.declaredAt)-Date.parse(b.declaredAt));
 if(states){
  const mine=reports.find(x=>x.eventId===input.event.id);
  if(mine){mine.own=true;mine.i=input.interruption;}
  else reports.push({eventId:input.event.id,declaredAt:asOf,i:input.interruption,row:declared,own:true,appliedReplay:!declared});
 }
 if(!reports.length)return null;
 const parent=reports.map((_,k)=>k),find=k=>parent[k]===k?k:(parent[k]=find(parent[k])),join=(a,b)=>{a=find(a);b=find(b);if(a!==b)parent[Math.max(a,b)]=Math.min(a,b);};
 const keys=reports.map(x=>factsKey(x.i)),names=reports.map(x=>nameOf(x.i));
 for(let a=0;a<reports.length;a++)for(let b=0;b<reports.length;b++)if(a!==b&&(keys[a]===keys[b]||names[a]&&(names[a]===reports[b].eventId||names[a]===names[b])))join(a,b);
 const eps=episodesOf(program),appliedName=n=>!!n&&eps.some(e=>e.id===n||e.reports.some(b=>b.eventId===n));
 const by=new Map();reports.forEach((x,k)=>{const r=find(k);if(!by.has(r))by.set(r,[]);by.get(r).push(x);});
 // R7-D Phase 3.4 (PCG-R7D-F08-r1, R-F08-1): the clinical status of a declared break belongs to its episode, not to the report in force: an episode
 // any of whose reports the interruption screen classed clinical stays clinical (clinicalCause), whatever a later report restates.
 const groups=[...by.values()].map(list=>{const named=list.filter(x=>nameOf(x.i)),name=named.length?nameOf(named.at(-1).i):null,applied=appliedName(name)||list.some(x=>x.appliedReplay);return {identity:name??list[0].eventId,named:!!name||applied,reports:list,first:list[0],live:list.at(-1),own:list.some(x=>x.own),applied,clinicalCause:list.find(x=>interruptionScreen(x.i).clinical)??null};}).sort((a,b)=>Date.parse(a.first.declaredAt)-Date.parse(b.first.declaredAt));
 if(groups.length===1)return {groups,read:groups[0],separate:null,excluded:[],ask:null};
 const own=groups.find(g=>g.own)??null,open=groups.filter(g=>!g.applied),clinical=groups.find(g=>g.clinicalCause)??null;
 const latest=list=>own&&list.includes(own)?own:list.reduce((m,g)=>!m||Date.parse(g.live.declaredAt)>=Date.parse(m.live.declaredAt)?g:m,null);
 // A later break that names none has not said how it relates to the breaks before it, a kept correction of an applied break included.
 const unresolved=groups.filter((g,k)=>k>0&&!g.named);
 if(unresolved.length)return {groups,read:clinical??latest(open.length?open:groups),separate:null,excluded:[],ask:'INTERRUPTION_RELATION',unresolved};
 if(own?.applied&&open.length)return {groups,read:clinical??own,separate:null,excluded:[],ask:'CORRECTION_ACROSS_KEPT_BREAK'};
 if(open.length<=1){const g=open[0]??latest(groups);return {groups,read:clinical??g,separate:null,excluded:groups.filter(x=>x!==g),ask:null};}
 const end=g=>isoDay(g.live.i.endDate)?g.live.i.endDate:onDate(localDate(asOf,tz),-1);
 const head=open.reduce((m,g)=>!m||end(g)>end(m)||end(g)===end(m)&&Date.parse(g.live.declaredAt)>=Date.parse(m.live.declaredAt)?g:m,null);
 return {groups,read:clinical??head,separate:open,excluded:groups.filter(g=>g.applied),ask:null};
}
/** R7-D Phase 3.4 (PCG-R7D-F08-r1, R-F08-1): the route of an episode one of whose reports was classed clinical. A later report that names it and
 * restates its reason is recorded as the athlete's statement and still corrects its dates, length and text, but it never ends this route, opens a
 * nonclinical return or sets a return class; only a qualified clearance under G04, which the engine cannot take, could. */
function episodeClinical(g,tz){
 const x=g.clinicalCause,{clinical}=interruptionScreen(x.i),restated=g.live!==x&&!interruptionScreen(g.live.i).clinical;
 return {...clinical,reason:`The break reported on ${localDate(x.declaredAt,tz)} (episodeId ${g.identity}) was reported with a clinical or possibly clinical reason${clinical.screen.matched.length?' ('+clinical.screen.matched.join(', ')+')':''}: qualified assessment is needed and no nonclinical return is planned${restated?'. A later report restating that break as nonclinical is recorded as the athlete\'s statement; it does not end this route (only a qualified clearance could, and the coach cannot take one)':''}`,episode:{episodeId:g.identity,clinicalReportedOn:localDate(x.declaredAt,tz),restatedNonclinical:restated}};
}
/** The question a review gets while two or more breaks are on record, not applied, and a later one has not said how it relates to the earlier. */
function relationAsk(kept,kind,tz){
 const day=g=>localDate(g.first.declaredAt,tz),span=g=>`${g.live.i.startDate??'?'} to ${g.live.i.endDate??'?'}`,open=kept.groups,n=kept.unresolved.length;
 const later=kept.unresolved.map(g=>`the one reported on ${day(g)} (${span(g)}, episodeId ${g.identity})`).join(' and ');
 const event=['WEEKLY_REVIEW','RETURN_AFTER_PAUSE'].includes(kind)?'':`; the ${kind.toLowerCase().replace(/_/g,' ')} is sent again after the return`;
 return {action:'ASK',reason:`Breaks in training reported on ${open.map(g=>`${day(g)} (${span(g)})`).join(' and ')} are on record and not applied, and ${later} ${n>1?'do':'does'} not say how ${n>1?'they relate':'it relates'} to the earlier: report ${n>1?'each':'it'} again with an episodeId, the earlier break's if it corrects that break, or its own if it is a separate break. No break is replaced or joined to another on its own and the earlier facts need not be stated again; until then no return dose is chosen and the plan is not valid${event}`,
  missingInputs:['interruption.episodeId'],question:{kind:'INTERRUPTION_RELATION',breaks:open.map(g=>({episodeId:g.identity,reportedOn:day(g),startDate:g.live.i.startDate??null,endDate:g.live.i.endDate??null,named:g.named,...(g.applied?{correctsAppliedBreak:true}:{})})),unresolved:kept.unresolved.map(g=>g.identity)},
  counterfactuals:[counter('LATEST_REPLACES','REESTABLISH',false,'The newer break would erase the older one: last-write-wins over a fact'),counter('JOIN','REESTABLISH',false,'Two declarations are never made one interruption on their own (I9)'),counter('ASK','ASK',true,'Whether the newer break corrects the older or is separate is the athlete’s statement',{selected:true})]};
}
/** A correction of an applied break stated while a break not applied is on record (B4, read over declarations). */
function correctionAcrossAsk(kept,tz){
 const open=kept.groups.filter(g=>!g.applied),day=g=>localDate(g.first.declaredAt,tz);
 return {action:'ASK',reason:`This corrects a break a return already applied, but a break reported on ${open.map(day).join(' and ')} is on record and not applied yet: it is applied first (a return report or the week’s review, with no need to state it again), and a correction of an earlier break across it is then asked as any correction across a later break; nothing changes until then`,missingInputs:['interruption.episodeId'],counterfactuals:[counter('APPLY_CORRECTION','REESTABLISH',false,'Re-planning the earlier break would drop the break still on record'),counter('ASK','ASK',true,'The break not applied yet comes first',{selected:true})]};
}
/** R7-D DX-02: an event of another kind (a change or a signal of its own) that also declares an interruption: the interruption is screened
 * clinically first (clinicalRoute) and then asked to be reported on its own, so neither the event's change nor the stale plan is applied over it.
 * R7-D Phase 3.1: a break the record holds (recorded on `recordedOn`) is never asked again: a return report or the week's review applies it, then
 * the event is sent again; the event is never applied with it. */
function breakCarrierAsk(kind,recordedOn=null){
 const what=kind.toLowerCase().replace(/_/g,' ');
 if(recordedOn)return {action:'ASK',reason:`A break in training reported on ${recordedOn} is recorded and not applied yet: a return report or the week’s review applies it, with no need to state the break again, and then the ${what} is sent again; until then nothing changes and the plan is not valid`,missingInputs:['interruption.reportedOnItsOwn'],counterfactuals:[counter('APPLY_'+kind,'KEEP',false,'Applying the event over the plan would ignore the recorded break'),counter('REESTABLISH','REESTABLISH',false,'The return re-entry would drop the event’s own change'),counter('ASK','ASK',true,'The recorded break is applied first; the event is sent again after it',{selected:true})]};
 return {action:'ASK',reason:`A break in training is declared with this ${what} report: report the break on its own (as a return report, or with the week’s review) and then the ${what} again; until then nothing changes and the plan is not valid`,missingInputs:['interruption.reportedOnItsOwn'],counterfactuals:[counter('APPLY_'+kind,'KEEP',false,'Applying the event over the plan would ignore the declared break'),counter('REESTABLISH','REESTABLISH',false,'The return re-entry would drop the event’s own change'),counter('ASK','ASK',true,'The break and the event are reported separately',{selected:true})]};
}
/** The clinical route the review's own handler screen takes (clinical-screen-first), or null; a review of another kind has no screen of its own,
 * except an interruption it declares (R7-D DX-02), which is screened as a return report screens it. An exercise substitution reported with pain,
 * injury, illness or a functional limitation (substitutionClinical) is the substitution handler's own screen (AMENDMENT-10, QRE P3-4: documented). */
function clinicalRoute(kind,review){
 if(kind==='EXERCISE_SUBSTITUTION'){const sub=substitutionOf(review),own=sub&&typeof sub.exerciseId==='string'?substitutionClinical(sub):null;if(own)return own;}
 const stated=kind==='RETURN_AFTER_PAUSE'||declaresBreak(review)?interruptionScreen(interruptionOf(review)).clinical:null;
 // R7-D Phase 3.4 (R-F08-1): the route of the clinical-cause episode the review reads, when its report in force no longer screens clinical.
 return stated??review?.[EPISODE_CLINICAL]??null;
}
/** R7-D Phase 3.4 (R-F08-1): the key under which a review carries the clinical route of the episode it reads (keptBreaks, episodeClinical). */
const EPISODE_CLINICAL=Symbol('R7-D Phase 3.4: the clinical route of the episode a review reads (R-F08-1)');
/**
 * Reason-based substitution (DR-134; B0-C06 condition 8, B0-C07, B0-C09): it overrides the cadence, MAIN retention and a FIXED preference,
 * never safety, policy or agency. The clinical screen comes first: pain, injury, illness or a functional limitation route to a human for the
 * dependent scope; an unclear report is asked. SKILL_MISMATCH steps back along the skill ladder (or to a lower-skill configuration of the same
 * pattern); a confirmed nonclinical dislike or discomfort takes the best same-pattern alternative (familiar, close variation, subpattern, pattern).
 * The configuration set aside is never selected or rotated back; the new one starts with establishment; nothing is converted.
 */
function exerciseSubstitution(ctx){
 const {program,review,w,sk}=ctx,sub=substitutionOf(review),rep=sk.repertoire;
 if(!sub||typeof sub.exerciseId!=='string')return {action:'ASK',reason:'Say which exercise should change and why',missingInputs:['substitution.exerciseId','substitution.reason']};
 const clinical=substitutionClinical(sub);
 if(clinical)return clinical;
 const reason=String(sub.reason??'').toUpperCase();
 if(!['SKILL_MISMATCH','NONCLINICAL_DISCOMFORT_OR_PREFERENCE'].includes(reason))return {action:'ASK',reason:'Say why the exercise should change: it cannot be done with steady technique, or a dislike or discomfort without pain',missingInputs:['substitution.reason']};
 if(reason==='NONCLINICAL_DISCOMFORT_OR_PREFERENCE'&&sub.nonclinicalConfirmed!==true)return {action:'ASK',reason:'Confirm there is no pain, injury or functional limitation with this exercise; with pain it goes to a qualified person instead',missingInputs:['substitution.nonclinicalConfirmed']};
 const X=configurationOf(sub.exerciseId),ahead=program.weeks.slice(w).flatMap(x=>x.sessions).filter(s=>ctx.ahead(s)),rows=ahead.flatMap(s=>s.prescription?.exercises??[]).filter(e=>e.id===sub.exerciseId);
 if(!X||!rows.length)return {action:'ASK',reason:sub.exerciseId+' is not in the sessions still ahead',missingInputs:['substitution.exerciseId']};
 const role=rows[0].role,c=program.canonical,available=new Set([...(c.athlete.equipment??[]),'BODYWEIGHT']),setAside=new Set([...(c.athlete.strengthSelections??[]).filter(x=>x.setAside).map(x=>x.from),X.id]);
 const familiar=new Set((c.athlete.knownExercises??[]).filter(k=>k.familiar!==false).map(k=>k.id)),ladder=new Set(c.athlete.ladderReached??[]),maxSkill=['NONE','NOVICE'].includes(c.athlete.strengthExperience)?0:1;
 const fits=e=>!!e&&admitted(e,rep)&&e.pattern===X.pattern&&e.roles.includes(role)&&e.equipment.every(q=>available.has(q))&&!setAside.has(e.id)&&(familiar.has(e.id)||ladder.has(e.id)||skillRank(e.skill)<=maxSkill);
 // A named target that is not in the repertoire is asked, never replaced by an automatic pick (QE-R7B-08).
 if(sub.to!==undefined&&sub.to!==null&&!configurationOf(sub.to))return {action:'ASK',reason:String(sub.to)+' is not an exercise of the repertoire; name another exercise of the same pattern, or leave the choice to the plan',missingInputs:['substitution.to']};
 const named=sub.to?configurationOf(sub.to):null;if(named&&!fits(named))return {action:'ASK',reason:sub.to+' cannot replace '+X.id+' here (pattern, role, skill or equipment)',missingInputs:['substitution.to']};
 // The candidates in the order of the reason's rule (unchanged; the first one is the R7-B choice): the athlete's named exercise; after a SKILL_MISMATCH
 // the previous rung on its ladder, then a lower skill or another kind of the same pattern (lowest first); after a nonclinical preference the best
 // same-pattern alternatives (familiar, close variation, subpattern, pattern).
 const order=named?[named]:reason==='SKILL_MISMATCH'?[...ladderPrevious(X.id).map(configurationOf).filter(fits),...CONFIGURATIONS_SAME(X).filter(fits).filter(e=>skillRank(e.skill)<skillRank(X.skill)||e.kind!==X.kind).sort((a,b)=>skillRank(a.skill)-skillRank(b.skill)||(a.id<b.id?-1:1))]:substitutesFor(X.id,{equipment:[...available],experience:c.athlete.strengthExperience,known:c.athlete.knownExercises.filter(k=>k.familiar!==false),role,auth:rep}).map(e=>configurationOf(e.id)).filter(fits);
 const candidates=[...new Map(order.map(e=>[e.id,e])).values()];
 if(!candidates.length)return {action:'ASK',reason:'No admissible alternative of the same pattern fits your equipment and skill; options: add equipment, or keep '+X.id,missingInputs:['substitution.to'],disclosures:[{id:'NO_ADMISSIBLE_ALTERNATIVE',blocking:false,pattern:X.pattern,options:['Add equipment','Keep '+X.id]}]};
 // The slots where X is next in use (rotation included) take the new configuration from this week (QE-R7B-01).
 const kX=program.weeks.findIndex((x,i)=>i>=w&&x.sessions.some(s=>ctx.ahead(s)&&(s.prescription?.exercises??[]).some(e=>e.id===X.id))),slots=kX<0?[]:slotsInUse(ctx.sk.at(kX)??ctx.sk,kX,program.stateTrace[kX]?.strength??ctx.base.strength,X.id);
 // One configuration tried as the decision would apply it: SLIP when it cannot take X's place in every slot, otherwise the decision.
 const SLIP=Symbol('slip'),attempt=to=>{
  const selection={from:X.id,to:to.id,reason,fromWeek:w,setAside:true,decidedBy:review.event.id,slots,...(sub.text?{statedReason:String(sub.text).slice(0,200)}:{})};
  const r=rebuild(ctx,{canonical:x=>({...x,athlete:{...x.athlete,strengthSelections:[...(x.athlete.strengthSelections??[]),selection]}}),fromWeek:w,reason:X.id+' is replaced by '+to.id+' ('+(reason==='SKILL_MISMATCH'?'cannot be done with steady technique':'a nonclinical preference')+'); the new exercise starts with effort-guided establishment, nothing is converted',action:'SUBSTITUTE_FOR_REASON'});
  if(!r.proposal)return r;
  // The plan prescribes what the decision selects in every slot of X (QE-R7B-01; its residual QE-R7B-R2-04): a candidate that cannot take X's place in a
  // slot (it is already in that session) leaves the slot to a fallback, so the next candidate is tried; the athlete's named exercise is asked about.
  if(slipsFrom(ctx,r.proposal,X.id,to.id,kX))return SLIP;
  // A substitute that an equipment window ahead leaves without a lower option is asked about, never replaced by a harder one (QE-R7B-R2-03).
  const gap=skillMismatchGap(ctx,r.proposal,{accepted:sub.acceptGap===true,input:'substitution.acceptGap'});if(gap?.ask)return gap.ask;
  // The replaced exercise leaves every session ahead and the selected one takes its place; otherwise nothing is proposed and the athlete is asked.
  const proposed=r.proposal.weeks.slice(w).flatMap(x=>x.sessions).filter(s=>ctx.ahead(s)&&s.status!=='SKIPPED'),later=proposed.filter(s=>s.prescription?.modality==='STRENGTH'),has=id=>later.some(s=>s.prescription.exercises.some(e=>e.id===id));
  // QE-R7B-OBS-04: in the taper, race and post-event weeks the planner keeps a substitute this program has not performed out of the sessions (a
  // configuration already performed stands in, or the slot is left out), so the substitute may first appear after the post-event week.
  const stands=proposed.flatMap(s=>(s.eventStandIns??[]).filter(g=>g.setAside===X.id&&g.selected===to.id).map(g=>({...g,week:s.weekIndex,sessionId:s.id})));
  if(has(X.id)||!has(to.id)&&!stands.length)return {action:'ASK',reason:to.id+' cannot take the place of '+X.id+' in the sessions ahead; name another exercise of the same pattern',missingInputs:['substitution.to']};
  const event=stands.length?eventWeekDisclosure(X,to,stands,has(to.id)):null;
  return {...r,...(event?{reason:r.reason+'; no new exercise starts in the taper, race or post-event weeks, so '+to.id+' starts after the post-event week'}:{}),disclosures:[...(r.disclosures??[]),...(event?[event]:[]),...(gap?.disclosure?[gap.disclosure]:[])],substitutions:[{exerciseId:X.id,selected:to.id,reason,requiresEstablishment:true,stimulusChange:X.loading==='EXTERNAL'&&to.loading!=='EXTERNAL'?'A bodyweight or band exercise in place of a loaded one is a different stimulus, not an equivalent':null,...(event?{eventWeeks:{standIns:event.standIns,omittedSessions:event.omittedSessions,weeks:event.weeks,startsAfterEvent:has(to.id)}}:{})}]};
 };
 for(const to of candidates){
  const a=attempt(to);if(a!==SLIP)return a;
  if(named)return {action:'ASK',reason:to.id+' is already in a session with '+X.id+', so it cannot take its place there; name another exercise of the same pattern, or leave the choice to the plan',missingInputs:['substitution.to']};
 }
 // Every candidate of the reason's rule is already in a session with X (QR7B1-03): the question offers what acts. Keeping X changes nothing; naming
 // another exercise is offered only when one of the same pattern would take X's place, tried exactly as the athlete's named exercise would be.
 const tried=new Set(candidates.map(e=>e.id)),nameable=CONFIGURATIONS_SAME(X).some(e=>fits(e)&&!tried.has(e.id)&&!!attempt(e)?.substitutions);
 const why='Every admissible alternative of the same pattern ('+candidates.map(e=>e.id).join(', ')+') is already in a session with '+X.id+', so none can take its place there';
 return nameable?{action:'ASK',reason:why+'; keep '+X.id+', or name another exercise of the same pattern (substitution.to)',missingInputs:['substitution.to'],disclosures:[{id:'NO_ADMISSIBLE_ALTERNATIVE',blocking:false,pattern:X.pattern,options:['Keep '+X.id,'Name another exercise of the same pattern']}]}
  :{action:'ASK',reason:why+', and no other exercise of the same pattern can take its place now, so '+X.id+' stays in the plan',missingInputs:[],disclosures:[{id:'NO_ADMISSIBLE_ALTERNATIVE',blocking:false,pattern:X.pattern,options:['Keep '+X.id]}]};
}
/** QE-R7B-01 (its residual QE-R7B-R2-04): a template slot that held the replaced configuration, in a context in force from this week, that does not
 * hold the decision's configuration after it (that configuration is already in the session, so the slot fell back or stayed unfilled). */
function slipsFrom(ctx,proposal,xId,toId,kX=-1){
 // The week the replaced configuration is next in use, rotation included (QR7B1-02): each place it held in the sessions ahead of that week (pattern
 // and role) is held by the decision's configuration in that week, or recorded as kept out of an event week (eventStandIns). Counted over the week,
 // not per session: a capped novice's re-plan may move the full session to another day of the same week.
 if(kX>=0){
  const ahead=w=>w.sessions.filter(x=>ctx.ahead(x)),need=new Map(),put=(m,k,d)=>m.set(k,(m.get(k)??0)+d);
  for(const x of ahead(ctx.program.weeks[kX]))for(const e of x.prescription?.exercises??[])if(e.id===xId)put(need,e.pattern+'|'+e.role,1);
  for(const x of ahead(proposal.weeks[kX])){for(const e of x.prescription?.exercises??[])if(e.id===toId)put(need,e.pattern+'|'+e.role,-1);for(const g of x.eventStandIns??[])if(g.setAside===xId&&g.selected===toId)for(const k of [...need.keys()])if(need.get(k)>0){put(need,k,-1);break;}}
  if([...need.values()].some(v=>v>0))return true;
 }
 const before=skeletonOf(ctx.program,ctx.authority),after=skeletonOf(proposal,ctx.authority),seen=new Set();
 for(let k=ctx.w;k<proposal.weeks.length;k++){
  const b=before.at(k)??before,a=after.at(k)??after;if(seen.has(a))continue;seen.add(a);
  for(const key of ['templates','noviceTemplates'])for(const t of b[key]??[]){
   const t2=(a[key]??[]).find(x=>x.type===t.type&&x.index===t.index)??(a[key]??[]).find(x=>x.type===t.type);
   for(const row of t.rows.filter(r=>r.entry.id===xId))if(t2?.rows.find(r=>r.slot===row.slot)?.entry.id!==toId)return true;
  }
 }
 return false;
}
/**
 * The event-week slots a proposal fills with a stand-in or leaves out (session `eventStandIns`) that the program before it did not, in the sessions still
 * ahead, other than those a substitution's own disclosure already names (QR7B1-04; QE-R7B-OBS-04). Null when there is none. Its records are `slots`
 * (session, week, the configuration kept out, what stands in or null); a substitution's own disclosure lists stand-in ids as `standIns`.
 */
function newEventStandIns(prev,next,ahead,existing){
 const sig=g=>g.slot+':'+g.selected+':'+(g.inEventWeeks??''),was=new Map(prev.weeks.flatMap(x=>x.sessions.map(s=>[s.id,new Set((s.eventStandIns??[]).map(sig))])));
 const named=new Set(existing.filter(d=>d.id==='NO_NEW_EXERCISE_IN_EVENT_WEEKS'&&d.exerciseId).map(d=>d.exerciseId+'>'+d.selected));
 const rows=next.weeks.flatMap(x=>x.sessions.filter(s=>ahead(s)).flatMap(s=>(s.eventStandIns??[]).filter(g=>!was.get(s.id)?.has(sig(g))&&!named.has(g.setAside+'>'+g.selected)).map(g=>({...g,sessionId:s.id,week:x.index}))));
 if(!rows.length)return null;
 const after=next.phases?.phases?.at(-1)==='POST_EVENT'?'after this program':'after the post-event week';
 return {id:'NO_NEW_EXERCISE_IN_EVENT_WEEKS',blocking:false,informational:true,sessions:[...new Set(rows.map(g=>g.sessionId))],slots:rows.map(({sessionId,week,selected,inEventWeeks,setAside})=>({sessionId,week,selected,inEventWeeks:inEventWeeks??null,setAside:setAside??null})),
  detail:'No new exercise starts in the taper, race week or post-event week: '+rows.map(g=>g.inEventWeeks?`${g.inEventWeeks}, already done in this program, stands in for ${g.selected} in ${g.sessionId}`:`${g.selected}, not yet done in this program, is left out of ${g.sessionId}`).join('; ')+'; '+(rows.length>1?'they start ':'it starts ')+after,
  basis:'R6-EVENT-TRANSITION condition 7; B0-C05 condition 1; R6-SUBSTITUTION condition 8 (QE-R7B-OBS-04, QR7B1-04)'};
}
/** The disclosure of a substitution whose new configuration waits for the end of the event weeks (QE-R7B-OBS-04; R6-SUBSTITUTION condition 8). */
function eventWeekDisclosure(X,to,stands,startsAfter){
 const standIns=[...new Set(stands.map(g=>g.inEventWeeks).filter(Boolean))].sort(),left=stands.filter(g=>!g.inEventWeeks),weeks=[...new Set(stands.map(g=>g.week))].sort((a,b)=>a-b);
 const instead=standIns.length?`${standIns.join(' or ')}, already done in this program, takes the place of ${X.id}${left.length?' where it fits, and the slot is left out of the other sessions':''}`:`the place of ${X.id} is left out of those sessions (no exercise already done in this program fits it)`;
 return {id:'NO_NEW_EXERCISE_IN_EVENT_WEEKS',blocking:false,exerciseId:X.id,selected:to.id,standIns,omittedSessions:[...new Set(left.map(g=>g.sessionId))],weeks,
  detail:`${to.id} is new in this program, and no new exercise starts in the taper, race week or post-event week: in those weeks ${instead}. ${to.id} starts after the post-event week${startsAfter?' with effort-guided establishment':', beyond this program'}`,
  options:['Keep this plan',startsAfter?`Keep ${X.id} until after the event instead: make this change after the post-event week`:`Keep ${X.id} instead: this program ends with the post-event week`],basis:'R6-EVENT-TRANSITION condition 7; B0-C05 condition 1; R6-SUBSTITUTION condition 8 (QE-R7B-OBS-04)'};
}
const CONFIGURATIONS_SAME=X=>CATALOG_CONFIGURATIONS.filter(e=>e.pattern===X.pattern&&e.id!==X.id);
/**
 * QE-R7B-R2-03 (with QR7B1-01): a slot whose configuration was set aside for a SKILL_MISMATCH, whose substitute no longer fits and which has no
 * configuration in the direction of that reason (buildTemplates `asideGaps`), in a context in force from this week or an equipment window still
 * ahead, that this decision creates (a gap the program already holds was decided before). The plan never climbs the ladder in its place: the
 * decision asks, with two options that each act: keep the equipment (nothing changes), or confirm the change with that slot left out until the
 * equipment returns (`input`: true; R6-SUBSTITUTION condition 8: a pattern without a substitute is omitted and disclosed). The text names only the
 * equipment that is missing. Returns {ask}, {disclosure} once confirmed, or null when the decision creates no gap.
 */
function skillMismatchGap(ctx,next,{accepted=false,input}={}){
 const gapsOf=prog=>{const sk=skeletonOf(prog,ctx.authority),seen=new Set(),out=[],collect=(list,on,have)=>{for(const t of list??[])for(const g of t.asideGaps??[])out.push({...g,on,have});};
  for(let k=ctx.w;k<prog.weeks.length;k++){
   const s=sk.at(k)??sk;if(seen.has(s))continue;seen.add(s);const have=new Set([...(s.c.athlete.equipment??[]),'BODYWEIGHT']);collect(s.templates,null,have);collect(s.noviceTemplates,null,have);
   for(const win of (s.c.equipmentWindows??[]).filter(x=>!x.to||x.to>=ctx.asOfLocal)){const hv=new Set([...win.equipment,'BODYWEIGHT']);collect(s.templatesFor(win.equipment),win,hv);if(s.noviceTemplates)collect(s.templatesFor(win.equipment,{capped:true}),win,hv);}
  }
  return out;};
 const key=g=>[g.setAside,g.pattern,g.on?.from??'',g.on?.to??''].join('|'),known=new Set(gapsOf(ctx.program).map(key)),g=gapsOf(next).find(x=>!known.has(key(x)));
 if(!g)return null;
 const missing=[...new Set((configurationOf(g.substitute)?.equipment??[]).filter(q=>q!=='BODYWEIGHT'&&!g.have.has(q)))].map(q=>q.toLowerCase().replace(/_/g,' ')),when=g.on?` from ${g.on.from}${g.on.to?' to '+g.on.to:''}`:'',p=g.pattern.toLowerCase();
 const what=missing.length?`${g.substitute} needs ${missing.join(' and ')}, which is not available${when}`:`${g.substitute} cannot take its place${when}`;
 const base={id:'NO_LOWER_SKILL_ALTERNATIVE',pattern:g.pattern,setAside:g.setAside,substitute:g.substitute,missingEquipment:missing,...(g.on?{window:{from:g.on.from,to:g.on.to??null}}:{}),basis:'Catalog SKILL_MISMATCH rule; B0-C07 condition 1; R6-SUBSTITUTION condition 8 (QE-R7B-R2-03, QR7B1-01)'};
 if(accepted)return {disclosure:{...base,blocking:false,informational:true,accepted:true,detail:`${what}; ${g.setAside} was set aside because it could not be done with steady technique and no lower ${p} exercise fits the equipment left, so the ${p} slot is left out until the equipment returns, as confirmed; no harder exercise takes its place`,options:['Add the equipment back when it is available']}};
 return {ask:{action:'ASK',reason:`${what}, and ${g.setAside} was set aside because it could not be done with steady technique; no lower ${p} exercise fits the equipment left, and the plan never moves to a harder one in its place: keep that equipment, or confirm the change with the ${p} slot left out until the equipment returns (${input}: true)`,missingInputs:[input],
  disclosures:[{...base,blocking:false,options:['Keep the equipment',`Leave the ${p} slot out until the equipment returns`]}],
  counterfactuals:[counter('HARDER_FALLBACK','SUBSTITUTE',false,'A configuration above the one the athlete could do would raise the skill demand when equipment is lost'),counter('ASK','ASK',true,'Keeping the equipment or leaving the slot out is the athlete\u2019s decision',{selected:true})]}};
}
function targetSession(ctx){const id=ctx.review.targetSessionId??ctx.review.event.sessionId;return ctx.program.weeks.flatMap(x=>x.sessions).find(s=>s.id===id)??null;}
function missedSession(ctx){
 const {program,sk,w,review}=ctx,target=targetSession(ctx);
 if(!target)return weeklyReview(ctx,{extraReason:'Missed work is recorded as zero; no debt and no compensation'});
 // V1 Final Closure (SEC-V1FC-03): a missed session is a session of this week whose day has come. A session of another week, or one still ahead,
 // cannot be missed yet: it is asked about, never moved or copied (moving it would bring work forward or plan it twice).
 if(target.weekIndex!==w||target.date>ctx.asOfLocal)return {action:'ASK',reason:'The session named as missed is not a session of this week up to today: name the session that was not done',missingInputs:['targetSessionId'],counterfactuals:[counter('MOVE','MOVE',false,'A session of another week or still ahead is never moved as missed'),counter('ASK','ASK',true,'The session is asked about',{selected:true})]};
 // A session the record shows as done cannot also be missed: ask which is right, never repeat its content (QRE-R6-15).
 if((ctx.fullLedger??ctx.ledger).some(o=>o.sessionId===target.id&&(o.actual?.completed===true||Number(o.actual?.minutes)>0)))return {action:'ASK',reason:'The record already has an execution report for this session; confirm whether it was missed, or correct the report',missingInputs:['observations.correction'],counterfactuals:[counter('MOVE','MOVE',false,'Moving a session that was reported as executed would repeat its content'),counter('ASK','ASK',true,'Contradictory facts are asked about',{selected:true})]};
 const {best,cands}=missedMove({...ctx,sk:ctx.skw},program.weeks[w].sessions,target);
 const gateReview=weeklyReview(ctx,{extraReason:'Missed work is recorded as zero; next step repeats without debt'});
 if(best.action==='MOVE'&&!ctx.withhold?.includes('MOVE')){
  // The move is an adaptation of this week (R7-A.1 C4): recorded, so a later re-plan of the week applies it again.
  const next=adaptThisWeek(ctx,program,w,best.proposalSessions,adaptation(ctx,'MISSED_SESSION',{sessionId:target.id,slotId:best.id.replace(/^MOVE_TO_/,'')}));
  const proposal=finishProposal(program,sk,next,{eventId:review.event.id,asOf:ctx.asOf,action:'MOVE',fromWeek:w,throughWeek:w,sessionId:target.id,horizonsConsidered:HORIZONS});
  return {action:'MOVE',reason:best.reason,proposal,counterfactuals:cands.map(({proposalSessions,...c})=>c),horizons:{H0_SESSION:'Key stimulus preserved on a later chosen day',H1_WEEK:'No added interference; one easy run is replaced',H2_BLOCK:'Block progression continues',H3_GOAL_EVENT:'Goal trajectory unchanged'}};
 }
 // R7-C P3-02: when the gate review asks about unreported training, that question is the decision; it is never kept as a KEEP.
 if(gateReview.question?.kind==='UNREPORTED_TRAINING')return gateReview;
 return {...gateReview,action:gateReview.proposal?gateReview.action:'KEEP',reason:'Missed '+target.role.toLowerCase()+': zero work recorded, no debt; '+(gateReview.proposal?'the next comparable step repeats':'nothing else changes'),counterfactuals:[...cands.map(({proposalSessions,...c})=>c),...(gateReview.proposal?(gateReview.counterfactuals??[]).filter(c=>c.id!=='KEEP'):[])]};
}
function performanceSignal(ctx){
 const target=targetSession(ctx),{ledger,asOf,sk}=ctx;
 if(!target){const g=weeklyReview(ctx);return g.proposal?g:{...g,reason:'The report names no session; the plan stays and the next steps are gated on executed sessions. '+(g.reason??'')};}
 const type=sessionType(target),r=recent(ledger,type,asOf,sk.op.learning.repeatedAdverseWindowDays),s21=recent(ledger,type,asOf,21),single=ctx.kind==='UNDERPERFORMANCE'||ctx.kind==='PROGRESSION_NOT_TOLERATED'?r.adverse<sk.op.learning.repeatedAdverseForRegression:s21.surplus<sk.op.learning.earnedProgressionSessions;
 const gateReview=weeklyReview(ctx);
 // R7-C P3-02: a gate review that asks about unreported training is the decision, never a KEEP.
 if(single&&!gateReview.proposal&&gateReview.question?.kind!=='UNREPORTED_TRAINING')return {...gateReview,action:'KEEP',reason:(ctx.kind.includes('UNDER')||ctx.kind.includes('NOT_TOLERATED')?'One adverse execution is a signal, not a trend':'One easier execution does not earn an extra step')+'; keep the plan and compare the next execution',counterfactuals:[counter('KEEP','KEEP',true,'Smallest effective decision under single-event evidence',{selected:true}),counter('REGRESS','REGRESS',false,'Repeated comparable adverse responses are required before regression'),counter('EXTRA_PROGRESSION','EARNED',false,'Repeated comparable surplus is required before an extra step')]};
 return gateReview;
}
function fatigue(ctx){
 const {program,sk,w,review}=ctx,week=program.weeks[w],systemic=ctx.kind==='SYSTEMIC_FATIGUE',region=String(review.signals?.region??'LOWER').toUpperCase();
 const sessions=fatigueSessions({...ctx,sk:ctx.skw},week.sessions,{systemic,region});
 const changed=sessions.filter((s,i)=>hash(s)!==hash(week.sessions[i])).length;
 const keep=counter('KEEP','KEEP',!changed,'Nothing affected remains this week; monitor function',{order:0}),reduce=counter(systemic?'REMOVE_REMAINING_HARD_WORK':'REMOVE_AFFECTED_OPTIONAL','REDUCE',changed>0,systemic?'Remove the remaining hard suffix; keep easy participation':'Remove only optional local work for the affected region; essentials stay',{changeCount:changed,order:1}),wider=counter('BLOCK_ADJUSTMENT','LARGER_REPLAN',false,'No evidence yet that a wider change is necessary; repeated converging signals would justify it',{order:2});
 // With nothing left to reduce the report reviews the week with its signal, recorded so that a later review of the week keeps it (R7-A.1 C4).
 if(!changed){const signal=systemic?{...ctx,program:{...program,weeks:program.weeks.map((x,i)=>i!==w?x:{...x,adaptations:[...(x.adaptations??[]),adaptation(ctx,'SYSTEMIC_SIGNAL')]})}}:ctx,g=weeklyReview(signal,{systemicSignal:systemic});return {...g,reason:(systemic?'Converging fatigue signal: ':'Local fatigue: ')+g.reason,counterfactuals:[{...keep,selected:!g.proposal},reduce,wider,...(g.counterfactuals??[])]};}
 // The reduction is an adaptation of this week (R7-A.1 C4): recorded, so a later re-plan of the week applies it again.
 const next=adaptThisWeek(ctx,program,w,sessions,adaptation(ctx,ctx.kind,systemic?{}:{region}));
 reduce.selected=true;
 return {action:'REDUCE',reason:reduce.reason,proposal:finishProposal(program,sk,next,{eventId:review.event.id,asOf:ctx.asOf,action:'REDUCE',fromWeek:w,throughWeek:w,horizonsConsidered:HORIZONS}),counterfactuals:[keep,reduce,wider],horizons:{H0_SESSION:'Remaining affected work reduced',H1_WEEK:'Essential participation kept',H2_BLOCK:'Next week is gated by this week’s evidence at the weekly review',H3_GOAL_EVENT:'No goal change from one fatigue signal'},nextObservation:systemic?'Report function and recovery; if signals persist or include illness, pain or injury, route to qualified assessment':'Report whether local fatigue resolves before the next session of that region'};
}
// ---------- V1CP F08 Situation 1 (DR-148; PCG-V1CP-F08 RC-03..RC-07; SSCTR-V1CP Q05, Q06): "not 100%" ----------
const weekOfDay=(program,date)=>Math.max(0,Math.min(program.weeks.length-1,Math.floor(dayGap(program.startDate,date)/7)));
const lastDayOf=(program,k)=>onDate(program.weeks[k].startDate,6);
const sportKey=s=>s==='RUN'?'run':'strength';
const sayS=s=>s==='RUN'?'running':'strength';
/** A start as a marker fixes it: the prescription summary and entry flag belong to the week placed, never to the stored start. */
const fixedState=s=>{const x=clone(s);delete x.planned;delete x.entryWeek;delete x.facts;return x;};
/** The reports that opened a window, oldest first (a report inside an open episode opens none: C-Q05-2). */
const episodesF08=ctx=>(ctx.f08??[]).filter(x=>x.fact===WELLBEING_DECLARED&&!x.wellbeing?.chained);
const marksOf=(week,episode,phase=null)=>(week?.adaptations??[]).filter(a=>a.kind==='WELLBEING_REDUCTION'&&a.episode===episode&&!a.endedBy&&(!phase||a.phase===phase));
/** The episode in force at week w: its window, its wait for the window-end check or its return still marks this week or a later one, or (V1CP
 * Fix-Forward NB-4) an elapsed ladder week of it had no check and was not repeated yet: no evidence-gated step is ever made by the calendar alone. */
function openEpisode(ctx){return openEpisodes(ctx).at(-1)??null;}
/** V1CP Fix-Forward NB-1 (C-1 as the SSCTR recheck modified it): every episode open at week w, oldest first. Each sport is governed by at most one:
 * a report that takes a sport ends that sport's part of the episode it took it from (endF08Marks by sport). */
function openEpisodes(ctx){return episodesF08(ctx).filter(ep=>ctx.program.weeks.slice(ctx.w).some(x=>marksOf(x,ep.eventId).length)||missedLadderWeek(ctx,ep,ctx.w));}
/** NB-1 (CH-r2-3 (c)): the conditions an episode answers for: its own and the unresolved ones its sports carried when they were taken into it. */
const condsOf=(ctx,ep)=>[...new Set([ep.wellbeing.condition,...sportsOf(ctx,ep).flatMap(s=>boundConds(ctx,ep,s).map(c=>c.condition))])];
/** NB-1: the sports episode `ep` still governs from week w (its unended markers), else the sports it was reported for that no later report took. */
const sportsOf=(ctx,ep)=>{const s=ctx.programmedSports.filter(x=>ctx.program.weeks.slice(ctx.w).some(wk=>marksOf(wk,ep.eventId).some(a=>a.rungs?.[x])));if(s.length)return s;const gone=takenAway(ctx,ep);return (ep.wellbeing.sports??[]).filter(x=>!gone.has(x));};
/** NB-1 (CH-r2-3 (c)): the sports later reports took from episode `ep` (a report records, per sport, the episode it took the sport from). */
const takenAway=(ctx,ep)=>new Set(episodesF08(ctx).flatMap(x=>Object.entries(x.wellbeing.takenFrom??{}).filter(([,id])=>id===ep.eventId).map(([s])=>s)));
const signsOfConds=conds=>Object.values(WARNING_SIGNS).filter(k=>conds.some(c=>signsFor(c).includes(k)));
const exerciseSignsOfConds=conds=>Object.values(EXERCISE_SIGNS).filter(k=>conds.some(c=>exerciseSignsFor(c).includes(k)));
/** NB-1: one check can answer several open episodes (check.kinds names the kind it had for each one); these are the checks of episode `id`. */
const kindFor=(x,id)=>x.check?.kinds?.[id]??(x.episode===id?x.check?.kind:undefined);
const checksFor=(ctx,id)=>(ctx.f08??[]).filter(x=>x.fact===WELLBEING_CHECKED&&kindFor(x,id)!==undefined);
/** NB-1 (CH-r2-2; SSCTR-FF-Q7 (i)): how restrictive a rung is, lower being more restrictive: R0 = WAIT, R1, R2, R3, then R4 = M (a MODERATE recipe step
 * is the recipe's own state with no rung operation, and any R0-R3 operation on that state is never above it). */
const RUNG_RANK={WAIT:0,R0:0,R1:1,R2:2,R3:3,R4:4,M:4};
const rankOf=g=>RUNG_RANK[typeof g==='string'?g:g?.rung]??4;
const minRung=(a,b)=>rankOf(a)<=rankOf(b)?a:b;
/** NB-1: the rung episode `ep` holds for sport s today (its marker covering today, else its next one), or null when it holds none for s. */
function rungInForce(ctx,ep,s){
 // A marker acts inside its own week only (an open wait ends with its week), so its days are read within that week.
 const day=ctx.asOfLocal,ms=ctx.program.weeks.flatMap(x=>marksOf(x,ep.eventId).map(a=>({a,end:a.endDate&&a.endDate<onDate(x.startDate,6)?a.endDate:onDate(x.startDate,6)}))).filter(({a})=>a.rungs?.[s]).sort((p,q)=>p.a.startDate<q.a.startDate?-1:p.a.startDate>q.a.startDate?1:0);
 const m=(ms.find(({a,end})=>a.startDate<=day&&end>=day)??ms.find(({a})=>a.startDate>day))?.a??null;
 return m?{ep,rung:m.rungs[s],entry:m.rungs[s]==='M'&&m.starts?.[s]==='FIXED',phase:m.phase}:null;
}
/** NB-1: the open episode governing sport s, with the rung it holds there today; null when none does. */
function governing(ctx,opens,s){for(const ep of [...opens].reverse()){const g=rungInForce(ctx,ep,s);if(g)return g;}return null;}
/** NB-1 ((vi)): the actual end of a report's window: the day before its own condition was answered improved early, else the end the athlete chose. */
const windowEndOf=(ctx,x)=>{const a=answerOf(ctx,x,{condition:x.wellbeing.condition,startDate:x.wellbeing.startDate});return a?.improved===true&&a.day<=x.wellbeing.endDate?onDate(a.day,-1):x.wellbeing.endDate;};
/**
 * NB-1 ((vi), CH-r2-9; PCG R-RC06-RC07-1; SSCTR-FF-Q6): the first window start of sport s's chain up to report `ep`, counted from its latest reset. A
 * reset is a whole ladder week of s executed after the chain's windows so far (every prescribed session executed with no adverse or conflicting
 * response, and that week's review answered with its check). Null once the chain has reset after its last window, or when it never covered s. An
 * early end, a declared break or a report on another sport never resets it.
 */
function chainStartFor(ctx,ep,s){
 const {program}=ctx,tz=program.timezoneOffsetMinutes??0,reports=chainReportsFor(ctx,ep,s);if(!reports.length)return null;
 const ids=new Set(reports.map(x=>x.eventId)),checked=wk=>reports.some(x=>checksFor(ctx,x.eventId).some(c=>['RETURN','WINDOW_END'].includes(kindFor(c,x.eventId))&&!(c.check?.signsYes?.length)&&localDate(c.declaredAt,tz)>=wk.startDate&&localDate(c.declaredAt,tz)<=onDate(wk.startDate,7)));
 const reset=(after,before)=>program.weeks.some((wk,k)=>k<ctx.w&&wk.startDate>after&&lastDayOf(program,k)<before&&(wk.adaptations??[]).some(a=>a.kind==='WELLBEING_REDUCTION'&&ids.has(a.episode)&&a.phase==='LADDER'&&!a.endedBy&&a.startDate<=wk.startDate&&a.rungs?.[s])&&executionOf(ctx,wk.sessions.filter(z=>z.sport===s)).all&&checked(wk));
 let start=reports[0].wellbeing.startDate,end=windowEndOf(ctx,reports[0]);
 for(const x of reports.slice(1)){if(reset(end,x.wellbeing.startDate))start=x.wellbeing.startDate;const e=windowEndOf(ctx,x);if(e>end)end=e;}
 return reset(end,'9999-12-31')?null:start;
}
/**
 * V1CP Fix-Forward NB-4 (SSCTR-V1CPI-04 as the recheck ruled; SSCTR-V1CPR-04): the earliest elapsed whole ladder week of episode `ep` before week `w`
 * with no check of its own (the episode's return or window-end check dated in that week or on the Monday after) that no later restart has repeated
 * yet, with the sports its markers step (per sport: NB-1), leaving out a sport a later report took. It counts as not executed: its rung repeats from
 * the current week, with no debt (restartLadder). Null if none.
 */
function missedLadderWeek(ctx,ep,w){
 const {program}=ctx,tz=program.timezoneOffsetMinutes??0,gone=takenAway(ctx,ep),checks=checksFor(ctx,ep.eventId).filter(x=>['RETURN','WINDOW_END'].includes(kindFor(x,ep.eventId))).map(x=>localDate(x.declaredAt,tz));
 // V1CP Fix-Forward cycle (QRE-FF-01; C-Q05-6): a ladder week behind a readiness restart or a declared break's return (a READINESS_RESTART or REESTABLISH
 // dated on or after that week's start) belongs to an episode they superseded: it never re-opens the episode or lays its ladder over their return.
 const behind=k=>program.decisions.some(d=>['REESTABLISH','READINESS_RESTART'].includes(d.action)&&typeof d.asOf==='string'&&localDate(d.asOf,tz)>=program.weeks[k].startDate);
 for(let k=0;k<Math.min(w,program.weeks.length);k++){
  const ms=marksOf(program.weeks[k],ep.eventId,'LADDER').filter(m=>m.startDate<=program.weeks[k].startDate);if(!ms.length||behind(k))continue;
  // V1CP Fix-Forward cycle (SSCTR-FFR-01): a check alone never makes a week done: a checked week is skipped for a sport only when its prescribed
  // sessions of that sport were all executed with no adverse or conflicting response; a check sent outside the weekly review of an unexecuted
  // week leaves it not done, so its rung repeats.
  const from=program.weeks[k].startDate,to=onDate(from,7),checked=checks.some(d=>d>=from&&d<=to),wk=program.weeks[k];
  const done=s=>{const own=wk.sessions.filter(x=>x.sport===s);return !own.some(x=>x.prescription&&!x.optional&&x.status!=='SKIPPED')||executionOf(ctx,own).all;};
  const sports=[...new Set(ms.flatMap(m=>Object.keys(m.rungs??{})))].filter(s=>!gone.has(s)&&!(checked&&done(s))&&!program.weeks.slice(k+1).some(x=>marksOf(x,ep.eventId,'LADDER').some(a=>Number.isInteger(a.repeatOf?.[s])&&a.repeatOf[s]<=k)));
  if(sports.length)return {k,sports};
 }
 return null;
}
/** NB-4: the episode's ladder from week `at` restarted at the missed week's rung for its sports (that step and the steps that followed it, as recorded),
 * the first one recording which week it repeats; other sports keep their steps from `at`. Markers only (the caller composes). */
function restartLadder(ctx,program,ep,miss,at){
 const fromK=stepsFrom(program,ep,miss.k),fromAt=stepsFrom(program,ep,at),lists={};
 for(const s of new Set([...Object.keys(fromK),...Object.keys(fromAt)]))lists[s]=miss.sports.includes(s)&&fromK[s]?.length?[{...fromK[s][0],repeatOf:miss.k},...fromK[s].slice(1)]:fromAt[s]??[];
 return withLadder(ctx,program,ep,{k:at,day:program.weeks[at].startDate,lists,easySlot:false});
}
const missedSaid=(program,miss,when)=>`${miss.sports.map(sayS).join(' and ')}: the week of ${program.weeks[miss.k].startDate} was not done as planned or had no review with your check, so it counts as not done and its step repeats from ${when} (no debt)`;
/**
 * V1CP Fix-Forward NB-1 (CH-r2-3, -5, -6, -7; SSCTR-V1CPFF-DECISION-r1 FF-Q7): Situation 1 is held per sport. The conditions bound to sport s in report
 * E are its own and the unresolved ones it carried for s from the report it took s from, one entry per condition (earliest start, latest end, most
 * restrictive rung), each with its own end, items and persistence route.
 */
function boundConds(ctx,E,s){
 const v=E.wellbeing,by=new Map();
 for(const c of [{condition:v.condition,episode:E.eventId,startDate:v.startDate,endDate:v.endDate,rung:v.rungs?.[s]??v.rung},...(v.carried?.[s]??[])]){const x=by.get(c.condition);by.set(c.condition,x?{...x,startDate:c.startDate<x.startDate?c.startDate:x.startDate,endDate:c.endDate>x.endDate?c.endDate:x.endDate,rung:minRung(x.rung,c.rung)}:{...c});}
 return [...by.values()];
}
/** CH-r2-6: the improvement answer for condition c in the checks of report E made after its report day: answered improved once, it stays answered (a
 * later report of it is a recurrence, CH-r2-8); otherwise the latest not-improved answer, or null. Each check answers per condition. */
function answerOf(ctx,E,c){
 const tz=ctx.program.timezoneOffsetMinutes??0,xs=checksFor(ctx,E.eventId).map(x=>({x,day:localDate(x.declaredAt,tz)})).filter(({day})=>day>c.startDate).sort((p,q)=>Date.parse(p.x.declaredAt)-Date.parse(q.x.declaredAt));
 let last=null;
 for(const {x,day} of xs){const v=x.check?.improvedBy?x.check.improvedBy[c.condition]??x.check.improvedBy[`${c.condition}@${c.episode}`]:kindFor(x,E.eventId)==='WINDOW_END'&&x.episode===E.eventId&&c.condition===E.wellbeing.condition?x.check?.improved:undefined;
  if(v===true)return {improved:true,at:x.declaredAt,day};if(v===false)last={improved:false,at:x.declaredAt,day};}
 return last;
}
const unresolvedOf=(ctx,E,s)=>boundConds(ctx,E,s).filter(c=>answerOf(ctx,E,c)?.improved!==true);
/** CH-r2-6, -7: per open report, each sport it governs with its unresolved conditions; a sport with none left is in its return. */
const unitsOf=(ctx,eps)=>eps.flatMap(E=>sportsOf(ctx,E).map(s=>({E,s,U:unresolvedOf(ctx,E,s)})));
/** NB-1: `sports` leave report `id`'s markers of the given phases from `day` (week k on): earlier days of week k stay as history; later weeks drop them. */
function cutSports(program,id,sports,k,day,phases){
 const pick=(o,keep)=>o?Object.fromEntries(Object.entries(o).filter(([s])=>keep.includes(s))):o,part=(a,keep)=>({...a,rungs:pick(a.rungs,keep),...(a.starts?{starts:pick(a.starts,keep),fixed:pick(a.fixed,keep)}:{}),hold:pick(a.hold,keep),...(a.repeatOf?{repeatOf:pick(a.repeatOf,keep)}:{})});
 return {...program,weeks:program.weeks.map((x,i)=>{if(i<k||!x.adaptations)return x;const list=[];
  for(const a of x.adaptations){
   if(a.kind!=='WELLBEING_REDUCTION'||a.episode!==id||a.endedBy||!phases.includes(a.phase)){list.push(a);continue;}
   const all=Object.keys(a.rungs??{}),take=all.filter(s=>sports.includes(s)),keep=all.filter(s=>!sports.includes(s));
   if(!take.length){list.push(a);continue;}
   if(keep.length)list.push(part(a,keep));
   if(i===k&&a.startDate<day)list.push({...part(a,take),endDate:onDate(day,-1)});
  }
  const y={...x};if(list.length)y.adaptations=list;else delete y.adaptations;return y;})};
}
/**
 * CH-r2-5: report E's window and wait markers for sport s from `day`: the most restrictive rung of the sport's unresolved conditions until the first of
 * their ends, then the wait for the check (no session, without debt); a condition already past its end with no answer waits from `day`. Later window
 * weeks hold `start` (the state the window holds). The other sports and reports keep their markers.
 */
function markSport(ctx,program,E,s,day,start){
 const U=unresolvedOf(ctx,E,s);if(!U.length)return program;
 const k=weekOfDay(program,day),end=U.some(c=>c.endDate<day)?onDate(day,-1):U.map(c=>c.endDate).sort()[0],rung=U.reduce((r,c)=>minRung(r,c.rung),'R4'),waitFrom=onDate(end,1),region=E.wellbeing.region,unwell=U.some(c=>SYSTEMIC_CONDITIONS.includes(c.condition));
 const p=cutSports(program,E.eventId,[s],k,day,['WINDOW','WAIT']);
 return {...p,weeks:p.weeks.map((x,i)=>{if(i<k)return x;const list=[...(x.adaptations??[])],first=i===k?day:x.startDate,last=lastDayOf(p,i);
  if(end>=first)list.push(adaptation(ctx,'WELLBEING_REDUCTION',{episode:E.eventId,phase:'WINDOW',region,...(unwell?{unwell}:{}),startDate:first,endDate:end<last?end:last,rungs:{[s]:rung},...(i>k&&start?{starts:{[s]:'FIXED'},fixed:{[s]:clone(start)}}:{}),hold:{[s]:true}}));
  if(last>=waitFrom)list.push(adaptation(ctx,'WELLBEING_REDUCTION',{episode:E.eventId,phase:'WAIT',region,...(unwell?{unwell}:{}),startDate:waitFrom>first?waitFrom:first,endDate:null,rungs:{[s]:'WAIT'},hold:{[s]:true}}));
  const y={...x};if(list.length)y.adaptations=list;else delete y.adaptations;return y;})};
}
/** CH-r2-8, -9 (warningSignInstrument.persistence; SSCTR-FF-Q6, -Q9): the strictest not-improved route among `conds`: the clinical hold with the
 * professional-assessment recommendation (interim wording, pending the clinical authority), unless every one is a need to rest (the declared break or
 * a new plan, the sessions waiting until then). Recorded. */
function persistenceRoute(conds,fact,why='NOT_IMPROVED'){
 if(conds.every(c=>c==='NEED_REST'))return {action:'ASK',reason:'You still need rest: report the stop as a break with its days, or start a new plan; your sessions keep waiting until then, and nothing returns by date alone',missingInputs:['interruption|restart'],recordFact:fact,recordAlways:true};
 const lead={RECURRENCE:'It came back after it had passed or clearly improved',FOURTEEN_DAYS:'This would make more than 14 days in a row of reduced training',NOT_IMPROVED:'It has not passed or clearly improved by the end of the days you chose'}[why];
 return {action:'CLINICAL_HUMAN_REQUIRED',status:'CLINICAL_HUMAN_REQUIRED',reason:`${lead}: stop training and seek a professional assessment. No training is planned while it stands, and your record keeps being kept; when you are ready to train again, tell us sport by sport`,guidance:{level:'PROFESSIONAL_ASSESSMENT',wordingStatus:'INTERIM_PENDING_G04'},recordFact:fact,recordAlways:true};
}
/** NB-1 ((vi), CH-r2-9): the reports of sport s's chain up to report `ep`, oldest first: a report that took s records the report it took it from
 * (`takenFrom`), so a report covering two sports from two chains continues each, and a disjoint report starts its own. */
const chainReportsFor=(ctx,ep,s)=>{const by=new Map(episodesF08(ctx).map(x=>[x.eventId,x])),out=[];for(let x=ep;x&&out.length<64&&!out.includes(x);x=by.get(x.wellbeing.takenFrom?.[s]??x.wellbeing.chainFrom?.[s])??null)out.unshift(x);return out;};
const checkOffer=ids=>({id:'WELLBEING_CHECK',type:'WELLBEING_CHECK',episodes:[...new Set(ids)],blocking:false,detail:'Tell us how you are: the warning signs, and whether it has passed or clearly improved; feeling better can end the reduction early'});
const needRestOffer=sports=>({id:'NEED_REST_ROUTE',type:'INTERRUPTION_OR_RESTART',sports:[...sports],blocking:false,detail:`You still need rest for ${sports.map(sayS).join(' and ')}: report the stop as a break with its days, or start a new plan; its sessions keep waiting until then, and nothing returns by date alone`});
/** The speed in force: the latest one a check stated before the return started, else the report's (Q06: it can change until then). */
const speedOf=(ctx,ep)=>checksFor(ctx,ep.eventId).filter(x=>x.check?.returnSpeed).map(x=>x.check.returnSpeed).at(-1)??ep.wellbeing.returnSpeed;
/** The athlete's sessions (prescribed, not optional) read from the record: all executed with no adverse or conflicting response, none executed,
 * or neither (the BR-Q4 completion test, per sport; returnLadder.transitionRule). */
function executionOf(ctx,sessions){
 const by=new Map();for(const o of ctx.fullLedger??ctx.ledger)if(o.sessionId&&!o.conflicted)by.set(o.sessionId,o);
 const rows=sessions.filter(s=>s.prescription&&!s.optional&&s.status!=='SKIPPED').map(s=>{const o=by.get(s.id);return {done:!!o&&(o.actual?.completed===true||Number(o.actual?.minutes)>0),adverse:!!o&&['ADVERSE','CONFLICTING'].includes(kindOf(o))};});
 return {all:rows.length>0&&rows.every(r=>r.done&&!r.adverse),none:!rows.some(r=>r.done),adverse:rows.some(r=>r.adverse),done:rows.some(r=>r.done)};
}
const sessionsIn=(program,sports,from,through)=>program.weeks.flatMap(x=>x.sessions).filter(s=>sports.includes(s.sport)&&s.date>=from&&s.date<=through);
/** The rungs of each return speed after a window (SSCTR-V1CP Q06): R-rungs of one executed week each, or the MODERATE recipe with its holds; V1CP
 * Fix-Forward SSCTR-FF-N1: more than moderateMaxDays without training (only through a long wait) is the R6 LONG class at every speed. */
function speedPlan(R,intent,days,speed){
 if(intent==='REDUCE_LIGHT')return {rungs:{FASTER:['R4'],BALANCED:['R3','R4'],CONSERVATIVE:['R3','R4','R4']}[speed]};
 if(intent==='REDUCE_SUBSTANTIAL')return {rungs:{FASTER:['R3','R4'],BALANCED:['R2','R3','R4'],CONSERVATIVE:['R2','R3','R4','R4']}[speed]};
 if(days>R.moderateMaxDays)return {recipe:'LONG',holds:'NONE'};
 if(days<=R.shortMaxDays&&speed!=='CONSERVATIVE')return {rungs:{FASTER:['R3','R4'],BALANCED:['R2','R3','R4']}[speed]};
 return {recipe:'MODERATE',holds:days<=R.shortMaxDays?'NONE':{FASTER:'NONE',BALANCED:'FIRST',CONSERVATIVE:'EACH'}[speed]};
}
/**
 * V1CP Fix-Forward (CH-r2-7; SSCTR-FF-Q1, -Q3, -N1; C-Q05-5; I-04): the return row of sport s of report E, its return starting on `from`. It reads the
 * days right before `from` that the windows and waits of the sport's chain held for it (the reduction the sport has been in without a break): the
 * most restrictive window rung gives the row (R0, R1: REST/LIGHT; R2: REDUCE_SUBSTANTIAL; R3: REDUCE_LIGHT).
 * - A REDUCE window whose planned sessions of s were all missed is rest of its days; one with no planned session of s follows its row as chosen; more
 *   than shortMaxDays waited for the check make it rest of the waited days (N1 (b)).
 * - REST/LIGHT rows read the rest days plus the waited days: up to shortMaxDays, then the MODERATE recipe rows up to moderateMaxDays, then the R6 LONG
 *   class (N1 (a)).
 * - FASTER after REDUCE_LIGHT goes straight to R4 only with a whole plan week of s at R3 inside the window, every session executed with no adverse
 *   response and that week's review answered with its check, and no adverse session of s in the window; otherwise R3, R4, which equals BALANCED and
 *   says so (FF-Q1, C-FF1-1).
 * - A partly executed or adverse REDUCE window repeats its rung first (I-04), except FASTER after REDUCE_LIGHT, whose R3 is that repeat.
 * The speed choice is never evidence (C-FF1-2): the rung evidence is the same at every speed.
 */
function sportPlan(ctx,E,s,speed,from){
 const {program}=ctx,R=ctx.sk.op.return,tz=program.timezoneOffsetMinutes??0,eps=chainReportsFor(ctx,E,s),ids=new Set(eps.map(x=>x.eventId));
 const mark=(d,phases)=>{const k=weekOfDay(program,d),wk=program.weeks[k];if(!wk||d<wk.startDate||d>lastDayOf(program,k))return null;return (wk.adaptations??[]).find(a=>a.kind==='WELLBEING_REDUCTION'&&ids.has(a.episode)&&phases.includes(a.phase)&&a.rungs?.[s]&&a.startDate<=d&&(!a.endDate||a.endDate>=d))??null;},at=d=>mark(d,['WINDOW','WAIT']);
 const did=d=>executionOf(ctx,sessionsIn(program,[s],d,d)).done;
 // V1 Coaching Integration Boundary (SSCTR-FFC-01): the days of each REDUCE window of the chain, by report, so each window keeps its own reading, and
 // the days scanned after the sport's last executed session (days without training, SSCTR-FF-N1).
 let rest=0,waited=0,reduce=0,minR='R4',winFrom=null,winTo=null,quiet=0,trained=false;const reduceBy=new Map();
 for(let g=0,d=onDate(from,-1);g<200;g++,d=onDate(d,-1)){const a=at(d);
  // V1CP Fix-Forward cycle (SSCTR-FFR-02; CH-r2-7 with FF-N1): a stretch of the chain's own return with no executed session of the sport, between
  // two of its windows, is days without training: it is read as waited days and the scan goes on into the earlier window. A return stretch with an
  // executed session stops the scan at the window (the sport trained then).
  if(!a){let e=d,n=0;while(n<120&&mark(e,['LADDER'])&&!did(e)){n++;e=onDate(e,-1);}if(n&&at(e)){waited+=n;if(!trained)quiet+=n;g+=n;d=onDate(e,1);continue;}break;}
  if(!trained&&did(d))trained=true;if(!trained)quiet++;
  const r=a.rungs[s];
  if(a.phase==='WAIT'){waited++;continue;}
  if(r==='R0'||r==='R1'||r==='WAIT')rest++;else{reduce++;const x=reduceBy.get(a.episode);if(x){x.from=d;x.days++;x.rung=minRung(x.rung,r);}else reduceBy.set(a.episode,{from:d,to:d,days:1,rung:r});}
  minR=minRung(minR,r==='WAIT'?'R0':r);winFrom=d;winTo=winTo??d;}
 const planned=list=>list.filter(x=>x.prescription&&!x.optional&&x.status!=='SKIPPED');
 const sess=winFrom?sessionsIn(program,[s],winFrom,winTo):[],ex=executionOf(ctx,sess),all=rest+reduce+waited;
 /** The reading of a REDUCE row from the sessions of the sport between `wf` and `wt` (the chain's windows, or one REDUCE window of it): a partly
  * executed or adverse window repeats its rung first (I-04); FASTER after REDUCE_LIGHT is R4 at once only after a whole executed and checked week. */
 const reduceReading=(row,rung,wf,wt)=>{
  const xs=sessionsIn(program,[s],wf,wt),e=executionOf(ctx,xs),plan=speedPlan(R,row,all,speed),partly=planned(xs).length>0&&(!e.all||e.adverse);
  if(row==='REDUCE_LIGHT'&&speed==='FASTER'){
   const checked=wk=>eps.some(x=>checksFor(ctx,x.eventId).some(c=>!(c.check?.signsYes?.length)&&localDate(c.declaredAt,tz)>=wk.startDate&&localDate(c.declaredAt,tz)<=onDate(wk.startDate,7)));
   const whole=program.weeks.some((wk,k)=>wk.startDate>=wf&&lastDayOf(program,k)<=wt&&executionOf(ctx,wk.sessions.filter(x=>x.sport===s)).all&&checked(wk));
   return whole&&!e.adverse?{...plan,read:'AS_CHOSEN',days:all,row}:{rungs:['R3','R4'],read:partly?'WINDOW_RUNG_REPEATED':'NO_WHOLE_WEEK',days:all,row};
  }
  return partly?{...plan,rungs:[rung,...plan.rungs],read:'WINDOW_RUNG_REPEATED',days:all,row}:{...plan,read:'AS_CHOSEN',days:all,row};
 };
 const restRow=!winFrom||['R0','R1'].includes(minR);
 let row=restRow?'REST':minR==='R2'?'REDUCE_SUBSTANTIAL':'REDUCE_LIGHT',days=rest+waited,read='AS_CHOSEN';
 if(row!=='REST'&&planned(sess).length&&ex.none){row='REST';days=all;read='READ_AS_REST';}
 else if(row!=='REST'&&waited>R.shortMaxDays){row='REST';days=waited;read='READ_AS_REST';}
 if(row!=='REST')return reduceReading(row,minR,winFrom,winTo);
 // V1CIB SSCTR-FFC-01 (CH-r2-7 with C-Q05-5 as precised in FF-Q3, and SSCTR-FF-N1: days without training are days without training): the REST row
 // reads every day of the chain's stretch after the sport's last executed session, so a REDUCE window none of whose planned sessions was executed is
 // rest of its days, and so is the part of a REDUCE window after its last executed session. A window with no planned session of the sport keeps its
 // row as chosen (FF-Q3) once the sport trained before it.
 if(quiet>days){days=quiet;read='READ_AS_REST';}
 // CH-r2 ('never less conservative than any report', with I-04): the REST row is never less conservative than a REDUCE window of the chain that held an
 // executed session, read on its own (a partly executed one repeats its rung first). No new number: both readings are the existing rows.
 const own=[...reduceBy.values()].filter(x=>{const xs=sessionsIn(program,[s],x.from,x.to);return planned(xs).length>0&&executionOf(ctx,xs).done;});
 return own.reduce((p,x)=>stricterPlan(p,reduceReading(x.rung==='R2'?'REDUCE_SUBSTANTIAL':'REDUCE_LIGHT',x.rung,x.from,x.to)),{...speedPlan(R,'REST',days,speed),read,days,row});
}
const PLAN_LEVEL={R2:2,R3:3,R4:4},PLAN_HOLDS={NONE:0,FIRST:1,EACH:2};
/** V1CIB (CH-r2): the more conservative of two return plans of one sport, by the existing order of the rows: the R6 LONG class, then the MODERATE
 * recipe (EACH, FIRST, NONE holds), then the rung lists (the first lower rung, then the longer list; a list that has ended has returned to the plan). */
function stricterPlan(a,b){
 const cls=p=>p.recipe==='LONG'?3:p.recipe?2:1;if(cls(a)!==cls(b))return cls(a)>cls(b)?a:b;
 if(a.recipe)return (PLAN_HOLDS[b.holds]??0)>(PLAN_HOLDS[a.holds]??0)?b:a;
 for(let i=0;i<Math.max(a.rungs.length,b.rungs.length);i++){const x=PLAN_LEVEL[a.rungs[i]]??9,y=PLAN_LEVEL[b.rungs[i]]??9;if(x!==y)return y<x?b:a;}
 return a;
}
const RUNG_WORDS={R2:'a much lighter week',R3:'an easier week',R4:'a week at your usual doses',M:'a lighter re-entry'};
function describePlan(R,p){
 if(p.rungs)return p.rungs.map(r=>RUNG_WORDS[r]).join(', then ')+', then your plan moves on with what you execute';
 if(p.recipe==='LONG')return 'a restart from your current capacity, your previous doses only as a ceiling, then your plan moves on with what you execute';
 return `a lighter re-entry and ${R.moderateStepsToPrior} conditional steps back to your previous doses${p.holds==='FIRST'?', its first week repeated once':p.holds==='EACH'?', each step repeated once':''}`;
}
/** The steps of a sport's return, one plan week each: FIXED starts hold the state before the window (or a recipe's entry: MODERATE, or the R6 LONG
 * restart, SSCTR-FF-N1); REPEAT the start of the week before (SSCTR-V1CP Q06). */
function ladderSteps(R,plan,held,sport){
 if(plan.rungs)return plan.rungs.map(r=>({rung:r,start:'FIXED',fixed:fixedState(held[sportKey(sport)])}));
 const e=returnEntry(R,plan.recipe==='LONG'?'LONG':'MODERATE',held,null),entry=fixedState(sport==='RUN'?e.runState:e.strengthState);
 const each=plan.holds==='EACH'?{each:true,ref:{walkStep:held.run?.walkStep??null}}:{};
 return [{rung:'M',start:'FIXED',fixed:entry,...each},...(plan.holds!=='NONE'?[{rung:'M',start:'REPEAT',...each}]:[])];
}
/** A week's review steps a sport only when no step of the return holds it: R2 and R3 are reduced weeks, and a week whose next week fixes or
 * repeats its start holds; the last held week is judged by the existing gates (returnLadder R4). */
const holdOf=(list,j)=>['R2','R3'].includes(list[j]?.rung)||!!list[j]?.partial||!!list[j+1]?.start;
/** The return markers of a report from week k for the sports in `lists`: per sport the step of each plan week (week k from `day`; a partial week
 * repeats its step the next week). V1CP Fix-Forward NB-1: only those sports leave the report's window and wait markers (from `day`) and its ladder
 * markers (from week k); its other sports keep theirs (a sport returns once its own conditions are answered). */
function withLadder(ctx,program,ep,{k,day,lists,easySlot=true}){
 const v=ep.wellbeing,first=Math.max(k,ctx.w),sports=Object.keys(lists),from=first===k?day:program.weeks[first].startDate;
 const cut=cutSports(cutSports(program,ep.eventId,sports,first,from,['WINDOW','WAIT']),ep.eventId,sports,first,program.weeks[first].startDate,['LADDER']);
 const weeks=cut.weeks.map((x,i)=>{
  if(i<first)return x;
  const list=[...(x.adaptations??[])];
  const j=i-k,rungs={},starts={},fixed={},hold={},repeatOf={};
  for(const [s,l] of Object.entries(lists)){const st=l[j];if(!st)continue;rungs[s]=st.rung;if(st.start)starts[s]=st.start;if(st.fixed)fixed[s]=st.fixed;hold[s]=holdOf(l,j);if(Number.isInteger(st.repeatOf))repeatOf[s]=st.repeatOf;}
  if(Object.keys(rungs).length)list.push(adaptation(ctx,'WELLBEING_REDUCTION',{episode:ep.eventId,phase:'LADDER',region:v.region,startDate:i===k?day:x.startDate,endDate:lastDayOf(program,i),rungs,...(Object.keys(starts).length?{starts,fixed}:{}),hold,step:j,...(Object.keys(repeatOf).length?{repeatOf}:{}),...(Object.values(lists).some(l=>l[j]?.each)?{each:true,ref:Object.values(lists).find(l=>l[j]?.each)[j].ref??null}:{})}));
  // After any window the first quality slot runs easy (C-Q06-2): with the first week at the held doses, or the recipe's entry (carried, D58).
  const r=lists.RUN;if(easySlot&&r&&r[j]&&(r[j].rung==='R4'||r[j].rung==='M')&&!r.slice(0,j).some(st=>st.rung==='R4'||st.rung==='M'))list.push(adaptation(ctx,'SHORT_RETURN_EASY',{episode:ep.eventId}));
  const y={...x};if(list.length)y.adaptations=list;else delete y.adaptations;return y;
 });
 return {...program,weeks};
}
/** The per-sport step lists of an episode's return markers from week `from` (the steps the markers record, in order). */
function stepsFrom(program,ep,from){
 const out={};
 for(let k=from;k<program.weeks.length;k++)for(const m of marksOf(program.weeks[k],ep.eventId,'LADDER'))for(const [s,r] of Object.entries(m.rungs??{}))(out[s]??=[])[k-from]={rung:r,start:m.starts?.[s]??null,fixed:m.fixed?.[s]??null,...(m.each?{each:true}:{}),...(Number.isInteger(m.repeatOf?.[s])?{repeatOf:m.repeatOf[s]}:{})};
 for(const s of Object.keys(out))out[s]=out[s].filter(Boolean);
 return out;
}
const returning=(state,sport,held)=>sport==='RUN'?state?.run?.mode==='RETURN'||state?.run?.mode==='WALK_JOG'&&Number.isInteger(held?.run?.walkStep)&&state.run.walkStep<held.run.walkStep:state?.strength?.returnEntry===true||Object.values(state?.strength?.exercises??{}).some(e=>Number.isInteger(e.returnStep));
/** Composes the sports of `lists` from week k with the return's first start, and, for the speed that holds each step of the recipe one more executed
 * week, extends the markers while the projection still shows the sport returning (each step week followed by its repeat). The other sports keep
 * their weeks (NB-1: a sport returns on its own). */
function composeReturn(ctx,program,ep,{k,lists,held,declared}){
 const sports=Object.keys(lists),base=k===ctx.w?ctx.base??program.stateTrace[k]:program.stateTrace[k];
 const start={runState:lists.RUN?.[0]?.fixed?clone(lists.RUN[0].fixed):clone(base.run),strengthState:lists.STRENGTH?.[0]?.fixed?clone(lists.STRENGTH[0].fixed):clone(base.strength)};
 const by={eventId:ctx.review.event.id,asOf:ctx.asOf};
 let view=program,next=composeWeeks(ctx,view,{fromWeek:k,start,startAuthority:anchoredStart(WEEK_START.RETURN_ENTRY,by),sports,declared});
 if(next.ask)return next;
 for(const s of sports.filter(s=>lists[s].some(st=>st.each))){
  for(let i=k+lists[s].length;i+1<program.weeks.length;i+=2){
   if(!returning(next.stateTrace[i],s,held))break;
   const l=[...stepsFrom({...view,weeks:next.weeks},ep,k)[s]];l[i-k]={rung:'M',start:null,each:true};l[i-k+1]={rung:'M',start:'REPEAT',each:true};
   view=withLadder(ctx,{...view,weeks:next.weeks,stateTrace:next.stateTrace},ep,{k,day:marksOf(next.weeks[k],ep.eventId,'LADDER').find(a=>a.rungs?.[s])?.startDate??program.weeks[k].startDate,lists:{[s]:l},easySlot:false});
   // V1CP Fix-Forward cycle (QRE-FF-02): week i now holds its recipe step: it is placed again under it (the race composition included).
   next=composeWeeks(ctx,view,{fromWeek:i,start:null,sports,declared});if(next.ask)return next;
  }
 }
 return {next,view};
}
/** One event id is one fact (SEC-V1CPI-10): the same payload again is a KEEP. V1CP Fix-Forward SB-2 (SEC-V1CPR-03; RC-01, the QE-R7B1-04 precedent):
 * any other payload under an id already on record is screened first, so a warning sign yes routes to the clinical hold (withHoldFact records it);
 * only a payload with every item no is asked for its own id. */
const replayOf=(ctx,fact,payload,what)=>{const id=ctx.review.event.id,again=(ctx.f08??[]).find(x=>x.eventId===id);
 // V1 Coaching Integration Boundary (the Founder's reused-id scenario; SEC-V1CPI-10, one event id is one fact): an id that already names a session report
 // on record is another fact's too: the payload is screened first, then its own id is asked; it is never recorded under that id.
 const report=!again&&(ctx.fullLedger??ctx.ledger??[]).some(o=>!o.fact&&o.eventId===id)&&!(ctx.review.observations??[]).some(x=>x?.eventId===id);
 if(!again&&!report)return null;if(again&&again.fact===fact&&again.inputHash===hash(payload))return {action:'KEEP',reason:`This ${what} is already recorded; nothing changes`,counterfactuals:[counter('KEEP','KEEP',true,`A ${what} recorded once is never applied twice`,{selected:true})]};const yes=signsYesIn(payload);if(yes.length)return signRoute(yes);return {action:'ASK',reason:report||again.fact!==fact?`This ${what} id already belongs to another fact on record; send it with its own id`:`This ${what} id already belongs to another ${what}; send a new one with its own id`,missingInputs:['event.id']};};
/** Q4 scoping (PCG-V1CP-F08 r2): the screen answered with the report, about anything other than, or worse than, what is reported. */
const screenDayOf=(v,tz)=>typeof v==='string'&&v.includes('T')&&utcTimestamp(v)?localDate(utcTimestamp(v),tz):dayOf(v);
const screenToday=ctx=>screenDayOf(ctx.review.eligibility?.assessedAt,ctx.program.timezoneOffsetMinutes??0)===ctx.asOfLocal;
/**
 * Situation 1 (DR-148; SSCTR-V1CP Q05, Q06; V1CP Fix-Forward, Founder D1, D4): the athlete is not 100%. A warning sign routes to the clinical hold
 * (readWellbeing). Otherwise a window of the athlete's days (3 to 14: a choice, never a minimum time unwell) opens at the rung of their intent for
 * the affected sports (systemic: both; local: the sports they state, a region limiting the strength rows); every week it covers holds those sports
 * where they were, and after it the affected sessions wait for the check: a sport's return starts only once the athlete answers it (C-Q05-1), early
 * from the next day if they feel better, climbing the chosen speed's rungs one executed plan week at a time. A report while reports are open is
 * chained per sport (chainedReport). The report is its own channel (RC-07): recorded as WELLBEING_DECLARED, never a declared break.
 */
function notFeeling100(ctx){
 const {program,review,asOfLocal}=ctx;
 const replay=replayOf(ctx,WELLBEING_DECLARED,review.wellbeing,'report');if(replay)return replay;
 const r=readWellbeing(review.wellbeing,{today:asOfLocal,programmed:ctx.programmedSports});
 if(r.clinical)return r.clinical;
 if(r.ask)return r.ask;
 if(!screenToday(ctx))return {action:'ASK',reason:'Answer the screening questions today with this report: they ask about anything other than, or worse than, what you report',missingInputs:['eligibility.assessedToday']};
 return chainedReport(ctx,openEpisodes(ctx),r.value);
}
const daysAsk=()=>({action:'ASK',reason:`Choose a reduction of ${WINDOW_DAYS_MIN} to ${WINDOW_MAX_DAYS} days; if you feel better earlier, the check can end it from the next day`,missingInputs:['wellbeing.days']});
/** Opens a Situation 1 window of report `v` on `program` (the plan, or the plan with the sports it takes ended in the reports it takes them from);
 * `extra` joins the record (V1CP Fix-Forward NB-1: per sport the rung it moves at and the conditions it carries, and the report it was taken from). */
function openWindow(ctx,v,program,extra){
 const {sk,w,review}=ctx,R=sk.op.return;
 // The state the window holds: this week's start (PlanningView), for every affected sport.
 const base=ctx.base??program.stateTrace[w],held={run:fixedState(base.run),strength:fixedState(base.strength)};
 // NB-1 (CH-r2-3 (c), -5): each sport's window comes from its own conditions: this report at its rung for that sport, and the conditions it carries.
 const record={...v,...extra},E={fact:WELLBEING_DECLARED,eventId:review.event.id,wellbeing:record},cx={...ctx,f08:[...(ctx.f08??[]),E]};
 let marked=program;for(const s of v.sports)marked=markSport(cx,marked,E,s,v.startDate,held[sportKey(s)]);
 const next=composeWeeks(ctx,marked,{fromWeek:w,start:{runState:clone(held.run),strengthState:clone(held.strength)},startAuthority:program.weeks[w].startAuthority,sports:v.sports,evidence:evidenceRule(ctx),declared:[...declaredOf(ctx),{start:v.startDate,end:v.endDate}]});
 if(next.ask)return askOf(next);
 const rungOf=s=>record.rungs?.[s]??v.rung,INTENT_OF={R0:'REST',R1:'LIGHT_ACTIVITY_ONLY',R2:'REDUCE_SUBSTANTIAL',R3:'REDUCE_LIGHT'};
 const plan=Object.fromEntries(v.sports.map(s=>[s,speedPlan(R,INTENT_OF[rungOf(s)]??'REST',v.days,v.returnSpeed)]));record.returnPlan=plan;
 const proposal=finishProposal(ctx.program,sk,next,{eventId:review.event.id,asOf:ctx.asOf,action:'WELLBEING_REDUCTION',fromWeek:w,wellbeing:record,horizonsConsidered:HORIZONS});
 const WHAT={R0:'rest',R1:'light activity only (optional walks)',R2:'much lighter sessions',R3:'easier sessions (no hard work)'};
 const groups=[...new Set(v.sports.map(rungOf))].map(r=>`${WHAT[r]} for ${v.sports.filter(s=>rungOf(s)===r).map(sayS).join(' and ')}`).join('; ');
 const ends=v.sports.map(s=>{const U=unresolvedOf(cx,E,s);return U.some(c=>c.endDate<v.startDate)?onDate(v.startDate,-1):U.map(c=>c.endDate).sort()[0];}).sort(),checkOn=onDate(ends[0],1);
 const carried=[...new Set(Object.values(record.carried??{}).flat().map(c=>c.condition))],say=c=>c.toLowerCase().replace(/_/g,' ');
 return {action:'WELLBEING_REDUCTION',reason:`You told us you are not 100% (${say(v.condition)}): ${groups} from ${v.startDate} to ${v.endDate}${v.region?` (${v.region.toLowerCase()}-body strength rows)`:''}${carried.length?`; what you reported before (${carried.map(say).join(', ')}) still holds where it is stricter, until you tell us it has passed or clearly improved`:''}. ${checkOn<=v.startDate?'Tell us how you are when you can':`On ${checkOn} tell us how you are; if you feel better before, the check can end it from tomorrow`}. Once it has passed or clearly improved, your return (${v.returnSpeed.toLowerCase()}) is ${describePlan(R,plan[v.sports[0]])}. Nothing returns to a previous dose by date alone; if a warning sign appears, stop and seek a professional assessment`,proposal,recordFact:wellbeingFact(program,review,ctx.asOf,record),
  disclosures:[{id:'WELLBEING_INSTRUMENT',blocking:false,informational:true,detail:'The warning-sign items are a sporting safety screen, not a medical assessment; answering no to all of them is your own statement, never a medical judgment'}],
  counterfactuals:[counter('KEEP','KEEP',false,'Training as planned ignores what you reported'),counter('WELLBEING_REDUCTION','REDUCE',true,'The window you chose, at existing doses, and a gradual return after it',{selected:true}),counter('RESTORE_BY_DATE','RESTORE',false,'Going back to the previous doses because the days have passed is never selected')],
  horizons:{H0_SESSION:'Sessions inside the window follow your choice',H1_WEEK:'No step for the affected sports while the window and its return hold them',H2_BLOCK:'The return climbs one executed week at a time from the state held before the window',H3_GOAL_EVENT:'A race stays on your calendar as your own event; during a reduction or return the coach plans no racing effort'},nextObservation:'Report each session as usual; at the end of the window tell us how you are'};
}
/** The windows the athlete declared with the open reports (their own and the conditions they carry): no run in them is unknown training. */
const declaredOf=ctx=>openEpisodes(ctx).flatMap(ep=>[ep.wellbeing,...Object.values(ep.wellbeing.carried??{}).flat()].map(c=>({start:c.startDate,end:c.endDate})));
/**
 * A report while reports are open (V1CP Fix-Forward NB-1: the chaining rule CH-r2 of SSCTR-V1CPFF-DECISION-r1, FF-Q7, with FF-Q6). It is screened
 * first (warning signs, today's screen: notFeeling100, CH-r2-1). Per sport at most one report governs (CH-r2-2), and per sport the result is never less
 * conservative than any report in force:
 * - a sport the report does not cover keeps its report, window, wait or ladder and its own check (CH-r2-4);
 * - a covered sport no report governs joins this report (CH-r2-3 (a)); a report on such sports only opens its own report and chain ((vii));
 * - the same condition as every unresolved condition bound to the sport, not more restrictive than the rung in force and ending within that
 *   condition's window (and the same strength region), changes nothing for that sport: KEEP with the check offered, D4's early end, not recorded and
 *   not persistence (CH-r2-3 (b));
 * - otherwise the sport moves to this report's window at the more restrictive of its rung and the rung in force (a wait is rest), carrying every
 *   condition bound to it that is not answered passed or clearly improved, each with its own end (CH-r2-3 (c)); another strength region merges into
 *   the whole sport;
 * - the same condition in its wait (no answer yet) is its not-improved answer, and after it was answered improved, before the sport's chain resets,
 *   a recurrence: either takes that condition's persistence route, never a new window (CH-r2-8; S06);
 * - per moved sport the reduction never runs more than 14 days from its chain's first window start: no day left is persistence (the strictest route
 *   among the chain's conditions and this one); otherwise the days are 1 to the smallest allowance, a continuation (CH-r2-9, FF-Q6). A fresh window
 *   keeps the Founder's 3 to 14 days.
 * Every report but the unchanged case is recorded, append-only; a taken sport's markers end from the report's day and keep their history (CH-r2-10).
 */
function chainedReport(ctx,opens,v){
 const {program,w,review,asOfLocal}=ctx,fact=x=>wellbeingFact(program,review,ctx.asOf,{...x,chained:true});
 const gov=Object.fromEntries(v.sports.map(s=>{const g=governing(ctx,opens,s);return [s,g?{...g,U:unresolvedOf(ctx,g.ep,s)}:null];})),governed=v.sports.filter(s=>gov[s]);
 // (vi): a declared break or a readiness restart never resets a sport's count: a sport no open report governs continues the chain they superseded.
 const prior=Object.fromEntries(v.sports.filter(s=>!gov[s]).map(s=>[s,supersededChain(ctx,s)]).filter(([,x])=>x)),head=s=>gov[s]?.ep??prior[s]??null;
 for(const s of v.sports){const E=head(s);if(!E)continue;const U=gov[s]?.U??unresolvedOf(ctx,E,s),of=chainReportsFor(ctx,E,s).map(x=>x.eventId);
  const waiting=U.some(c=>c.condition===v.condition&&c.endDate<asOfLocal);
  const recurred=!waiting&&chainStartFor(ctx,E,s)!==null&&chainReportsFor(ctx,E,s).some(x=>boundConds(ctx,x,s).some(c=>c.condition===v.condition&&answerOf(ctx,x,c)?.improved===true));
  if(waiting||recurred)return persistenceRoute([v.condition],fact({...v,of,persistence:waiting?'NOT_IMPROVED':'RECURRENCE'}),waiting?'NOT_IMPROVED':'RECURRENCE');
 }
 const same=s=>{const g=gov[s];if(!g?.U.length)return false;return g.U.every(c=>c.condition===v.condition)&&rankOf(v.rung)>=rankOf(g.rung==='WAIT'?'R0':g.rung)&&v.endDate<=g.U.map(c=>c.endDate).sort()[0]&&(s!=='STRENGTH'||(v.region??null)===(g.ep.wellbeing.region??null));};
 const taken=v.sports.filter(s=>!same(s)),moved=taken.filter(s=>gov[s]),counted=taken.filter(s=>head(s));
 if(!taken.length)return {action:'KEEP',reason:`What you report now is the same as what is already in force for ${governed.map(sayS).join(' and ')}, and not longer: nothing changes, and it does not count as a new report. If you feel better, tell us with the check (it can end the reduction early); if anything is new or worse, answer the warning signs there`,offers:[checkOffer(governed.map(s=>gov[s].ep.eventId))],counterfactuals:[counter('KEEP','KEEP',true,'The same report inside its own window changes nothing',{selected:true}),counter('WELLBEING_REDUCTION','REDUCE',false,'Opening another window would only repeat what is in force')]};
 const left=Object.fromEntries(counted.map(s=>{const st=chainStartFor(ctx,head(s),s);return [s,st?WINDOW_MAX_DAYS-dayGap(st,v.startDate):null];})),none=counted.filter(s=>left[s]!==null&&left[s]<=0);
 if(none.length)return persistenceRoute([...new Set([v.condition,...none.flatMap(s=>chainReportsFor(ctx,head(s),s).flatMap(x=>boundConds(ctx,x,s).map(c=>c.condition)))])],fact({...v,of:[...new Set(none.flatMap(s=>chainReportsFor(ctx,head(s),s).map(x=>x.eventId)))],persistence:'FOURTEEN_DAYS'}),'FOURTEEN_DAYS');
 const most=Math.min(...counted.map(s=>left[s]).filter(x=>x!==null));
 if(Number.isFinite(most)&&v.days>most)return {action:'ASK',reason:`With the days already on record this would make more than ${WINDOW_MAX_DAYS} days in a row: choose ${most>1?`1 to ${most} days`:'1 day'}; if you are still not well, seek a professional assessment`,missingInputs:['wellbeing.days']};
 if(!Number.isFinite(most)&&v.days<WINDOW_DAYS_MIN)return daysAsk();
 const rungs={},carried={},takenFrom={};let region=v.region;
 for(const s of moved){const g=gov[s],r=minRung(v.rung,g.rung==='WAIT'?'R0':g.rung);takenFrom[s]=g.ep.eventId;if(r!==v.rung)rungs[s]=r;if(g.U.length)carried[s]=g.U.map(c=>({condition:c.condition,episode:c.episode,startDate:c.startDate,endDate:c.endDate,rung:c.rung}));if(s==='STRENGTH'&&(g.ep.wellbeing.region??null)!==(v.region??null))region=null;}
 const fromEps=[...new Set(moved.map(s=>gov[s].ep))];
 let base=program;for(const ep of fromEps)base=endF08Marks(base,w,asOfLocal,review.event.id,ep.eventId,moved.filter(s=>gov[s].ep===ep));
 const kept=ctx.programmedSports.filter(s=>!taken.includes(s)&&governing(ctx,opens,s)),replaced=fromEps.length>0&&fromEps.every(ep=>!kept.some(s=>governing(ctx,opens,s)?.ep===ep));
 const chainFrom=Object.fromEntries(Object.entries(prior).filter(([s])=>taken.includes(s)).map(([s,x])=>[s,x.eventId]));
 const r=openWindow(ctx,{...v,sports:taken,region},base,{...(fromEps.length?{supersedes:fromEps[0].eventId}:{}),...(fromEps.length>1?{supersedesAll:fromEps.map(e=>e.eventId)}:{}),...(moved.length?{takenFrom}:{}),...(Object.keys(chainFrom).length?{chainFrom}:{}),...(Object.keys(rungs).length?{rungs}:{}),...(Object.keys(carried).length?{carried}:{})});
 const lead=fromEps.length?(replaced?'This replaces what you reported before (it ends from today)':`This takes ${moved.map(sayS).join(' and ')} from what you reported before (from today)`):opens.length?'This adds to what you reported before':Object.keys(chainFrom).length?`The days of what you reported before your break still count for ${Object.keys(chainFrom).map(sayS).join(' and ')} (at most ${WINDOW_MAX_DAYS} in a row)`:null;
 return r.action==='WELLBEING_REDUCTION'&&lead?{...r,reason:`${lead}${kept.length?`; ${kept.map(sayS).join(' and ')} keep${kept.length>1?'':'s'} what you reported before, with its own check`:''}. `+r.reason}:r;
}
/**
 * NB-1 ((vi): a declared break or a readiness restart never resets a sport's count; PCG R-RC06-RC07-1): the report whose chain sport s continues when no
 * open report governs it: the latest report whose markers for s a declared break or a readiness restart ended (never converted into it, RC-07,
 * C-Q05-6), while no whole plan week of s has been executed since with every prescribed session done and no adverse or conflicting response. Null
 * otherwise (the chain reset, or none was superseded).
 */
function supersededChain(ctx,s){
 const {program}=ctx,reports=episodesF08(ctx),ids=new Set(reports.map(x=>x.eventId));
 const ended=program.weeks.flatMap(wk=>(wk.adaptations??[]).filter(a=>a.kind==='WELLBEING_REDUCTION'&&a.endedBy&&!ids.has(a.endedBy)&&ids.has(a.episode)&&a.rungs?.[s])).sort((p,q)=>p.endDate<q.endDate?-1:p.endDate>q.endDate?1:0).at(-1);
 if(!ended)return null;
 const reset=program.weeks.some((wk,k)=>k<ctx.w&&wk.startDate>ended.endDate&&executionOf(ctx,wk.sessions.filter(z=>z.sport===s)).all);
 return reset?null:reports.find(x=>x.eventId===ended.episode)??null;
}
/** The Founder's window (D4, RC-16 r2): 3 to 14 days as the athlete's choice; a continuation of a chain may be shorter (SSCTR-FF-Q6). */
const WINDOW_MAX_DAYS=WINDOW_DAYS.max,WINDOW_DAYS_MIN=WINDOW_DAYS.min;
/** The items a check of this episode asks now: the exercise-response items once a session of the affected sports was executed since the episode
 * began or since the last check, or reported adverse (C-Q05-4). */
function executedSinceCheck(ctx,ep,through){
 const v=ep.wellbeing,last=checksFor(ctx,ep.eventId).map(x=>localDate(x.declaredAt,ctx.program.timezoneOffsetMinutes??0)).sort().at(-1),from=last&&last>=v.startDate?onDate(last,1):v.startDate;
 return executionOf(ctx,sessionsIn(ctx.program,v.sports,from,through)).done;
}
/**
 * V1CP Fix-Forward NB-1 (CH-r2-6; SSCTR-FF-Q3): the check of the open reports `eps`, read per condition. One check per review covers every open
 * report: the warning signs of the conditions bound to their sports, the exercise-response items after executed sessions, and, per unresolved
 * condition, whether it has passed or clearly improved: due at or after its own end; earlier, the athlete's choice from the day after its report
 * (D4's early end, with today's screen). Any yes routes to the clinical hold. Each answer applies to its condition: improved resolves it; not improved
 * at or after its end takes its persistence route (any condition but a need to rest: the clinical hold for every sport); before its end it changes
 * nothing. Answers that change nothing are not kept (SEC-V1CPR-06). {decision} when it routes or asks; else the units (report, sport, unresolved
 * conditions before this check), the recorded fact, a context that reads it, the sports a need to rest still holds, and the speed stated.
 */
function episodeCheck(ctx,eps,{weekly=false}={}){
 const {program,review,asOfLocal}=ctx,units=unitsOf(ctx,eps),all=units.flatMap(u=>u.U);
 const tag=c=>asOfLocal<=c.startDate?'SOON':asOfLocal>=c.endDate?'DUE':'EARLY';
 // A condition is answered by its name; two reports of the same condition on disjoint sports are answered apart (CONDITION@report: separate checks).
 const origins=new Map();for(const c of all){if(!origins.has(c.condition))origins.set(c.condition,new Set());origins.get(c.condition).add(c.episode);}
 const key=c=>origins.get(c.condition).size>1?`${c.condition}@${c.episode}`:c.condition;
 const due=[...new Set(all.filter(c=>tag(c)==='DUE').map(key))],early=[...new Set(all.filter(c=>tag(c)!=='DUE').map(key))].filter(k=>!due.includes(k));
 const conds=[...new Set(eps.flatMap(ep=>condsOf(ctx,ep)))];
 const r=readCheck(review.wellbeingCheck,{condition:conds[0],signs:signsOfConds(conds),xsigns:exerciseSignsOfConds(conds),due,early,exercise:eps.some(ep=>executedSinceCheck(ctx,ep,asOfLocal)),speed:all.length>0});
 const primary=eps.at(-1).eventId,kindOf=(ep,over)=>over?.has(ep)?'WINDOW_END':units.some(u=>u.E===ep&&!u.U.length)?'RETURN':'WINDOW';
 const record=(value,over=null)=>{const kinds=Object.fromEntries(eps.map(ep=>[ep.eventId,kindOf(ep,over)]));return checkFact(program,review,ctx.asOf,primary,value,kinds[primary],eps.length>1?kinds:null);};
 if(r.clinical)return {decision:{...r.clinical,recordFact:record({signsYes:r.clinical.warningSigns}),recordAlways:true}};
 if(r.ask)return {decision:weekly?{...r.ask,reason:'Before this week\'s review: '+r.ask.reason[0].toLowerCase()+r.ask.reason.slice(1)}:r.ask};
 const given=r.value.improvedBy??{},effect=c=>{const a=given[key(c)],t=tag(c);return t==='SOON'?null:a===true?'IMPROVED':a===false&&t==='DUE'?'NOT_IMPROVED':null;};
 const early_=all.some(c=>effect(c)==='IMPROVED'&&tag(c)==='EARLY');
 if(early_&&!screenToday(ctx))return {decision:{action:'ASK',reason:'Ending the reduction early needs today\'s screening answers: answer them with this check',missingInputs:['eligibility.assessedToday']}};
 const kept={};for(const c of all){const e=effect(c);if(e)kept[key(c)]=e==='IMPROVED';}
 const {improvedBy,...rest}=r.value,n=Object.keys(kept).length,over=new Set(units.filter(u=>u.U.some(c=>effect(c))).map(u=>u.E));
 const fact=record({...rest,improved:n===1?Object.values(kept)[0]:null,...(n?{improvedBy:kept}:{})},over),cx={...ctx,f08:[...(ctx.f08??[]),fact]};
 const failed=[...new Set(all.filter(c=>effect(c)==='NOT_IMPROVED').map(c=>c.condition))];
 if(failed.some(c=>c!=='NEED_REST'))return {decision:persistenceRoute(failed,fact,'NOT_IMPROVED')};
 return {units,fact,cx,needRest:[...new Set(units.filter(u=>u.U.some(c=>effect(c)==='NOT_IMPROVED')).map(u=>u.s))],speed:r.value.returnSpeed??null,early:early_,soon:all.some(c=>tag(c)==='SOON'&&given[key(c)]===true)};
}
/** NB-1: the units a check moves: `back`, the sports with every bound condition now answered improved (their return starts); `part`, the sports with
 * some answered and some left (their window or wait runs on at the rungs of those left). */
const checkMoves=(c)=>{const back=c.units.filter(u=>u.U.length&&!unresolvedOf(c.cx,u.E,u.s).length);return {back,part:c.units.filter(u=>u.U.length&&!back.includes(u)&&unresolvedOf(c.cx,u.E,u.s).length<u.U.length)};};
/**
 * The check (C-Q05-1, -4; CH-r2-6, -7; SSCTR-FF-Q3) outside the weekly review: a sport whose conditions are all answered improved starts its return
 * from the check's day (a mid-week first week is partial and repeats, I-02), at the athlete's latest speed (Q06), from the row its chain's window
 * calls for (sportPlan); a sport with conditions left keeps its window or wait at their rungs; a need to rest not improved keeps its sport waiting,
 * with the break or a new plan offered. Nothing returns to a previous dose by date alone (D1).
 */
function wellbeingCheck(ctx){
 const {program,w,review,asOfLocal}=ctx,eps=openEpisodes(ctx);
 if(!eps.length)return {action:'KEEP',reason:'No temporary reduction or return is in progress: there is nothing to check',counterfactuals:[counter('KEEP','KEEP',true,'Nothing to check',{selected:true})]};
 const replay=replayOf(ctx,WELLBEING_CHECKED,review.wellbeingCheck,'check');if(replay)return replay;
 const c=episodeCheck(ctx,eps);if(c.decision)return c.decision;
 const {fact,cx,needRest}=c,{back,part}=checkMoves(c),offers=needRest.length?[needRestOffer(needRest)]:[];
 if(!back.length&&!part.length){
  if(needRest.length)return persistenceRoute(['NEED_REST'],fact,'NOT_IMPROVED');
  const reason=c.units.every(u=>!u.U.length)?'Thank you: your return continues with what you execute':c.soon?'Thank you: your reduction started today and continues as you chose; from tomorrow this check can end it early if you feel better':c.speed?`Your return will be ${c.speed.toLowerCase()}; it starts once you tell us it has passed or clearly improved`:'Thank you: your reduction continues as you chose';
  return {action:'KEEP',reason,recordFact:fact,recordAlways:true,counterfactuals:[counter('KEEP','KEEP',true,'Nothing changes before you tell us it has passed or clearly improved',{selected:true})]};
 }
 const base=ctx.base??program.stateTrace[w],declared=declaredOf(ctx),say=x=>x.toLowerCase().replace(/_/g,' ');
 let view=program;const said=[],started={};
 for(const u of part)view=markSport(cx,view,u.E,u.s,asOfLocal,heldOf(program,u.E)[sportKey(u.s)]);
 for(const E of [...new Set(back.map(u=>u.E))]){
  const sports=back.filter(u=>u.E===E).map(u=>u.s),speed=c.speed??speedOf(ctx,E),held=heldOf(program,E),plans={},lists={};
  for(const s of sports){const p=sportPlan(cx,E,s,speed,asOfLocal),l=ladderSteps(ctx.sk.op.return,p,held,s);plans[s]=p;lists[s]=asOfLocal>program.weeks[w].startDate?[{...l[0],partial:true},...l]:l;}
  const r=composeReturn(cx,withLadder(cx,view,E,{k:w,day:asOfLocal,lists}),E,{k:w,lists,held,declared});
  if(r.ask)return askOf(r);
  view={...r.view,weeks:r.next.weeks,stateTrace:r.next.stateTrace};started[E.eventId]={speed,plans};said.push(returnReason(ctx,speed,plans));
 }
 const remark=[...new Set(part.map(u=>u.s))];
 if(remark.length){
  const n=composeWeeks(cx,view,{fromWeek:w,start:{runState:clone(base.run),strengthState:clone(base.strength)},startAuthority:view.weeks[w].startAuthority,sports:remark,declared});if(n.ask)return askOf(n);
  view={...view,weeks:n.weeks,stateTrace:n.stateTrace};
  said.push(...part.map(u=>`${sayS(u.s)}: what you reported (${unresolvedOf(cx,u.E,u.s).map(x=>say(x.condition)).join(', ')}) still holds until you tell us it has passed or clearly improved`));
 }
 const ids=Object.keys(started),action=ids.length?'WELLBEING_RETURN_START':'WELLBEING_REDUCTION',wellbeing=ids.length===1?{episode:ids[0],...started[ids[0]]}:ids.length?{episodes:started}:{adjusted:remark};
 const proposal=finishProposal(program,ctx.sk,{weeks:view.weeks,stateTrace:view.stateTrace},{eventId:review.event.id,asOf:ctx.asOf,action,fromWeek:w,wellbeing,horizonsConsidered:HORIZONS});
 return {action,reason:(c.early?'This ends that part of your reduction early, from today. ':'')+said.join('; '),proposal,recordFact:fact,...(offers.length?{offers}:{}),counterfactuals:[counter('RESTORE_BY_DATE','RESTORE',false,'The previous doses come back only through executed weeks, never at once'),counter(action,ids.length?'RETURN':'REDUCE',true,ids.length?'A gradual return at the speed you chose':'What you still reported keeps holding',{selected:true})]};
}
/** Why a return reads as it does (C-FF1-1: when FASTER equals BALANCED the decision says so, never that a step was skipped; C-FF3-2: no copy says
 * recovered, cleared or healed). */
const READ_TEXT={READ_AS_REST:' (the lighter sessions of your window were not done, or you waited long for the check, so they count as rest)',WINDOW_RUNG_REPEATED:' (your window\'s sessions were not all done as planned, so its step repeats first)',NO_WHOLE_WEEK:' (one easier week first at both the faster and the balanced speed: no whole week of your window was done and checked at its easier doses)'};
const returnReason=(ctx,speed,plans)=>`You told us it has passed or clearly improved: your return (${speed.toLowerCase()}) starts now, for ${Object.entries(plans).map(([s,p])=>`${sayS(s)}: ${describePlan(ctx.sk.op.return,p)}${READ_TEXT[p.read]??''}`).join('; ')}. Each step waits for a whole week done as planned; if a warning sign appears, stop and seek a professional assessment`;
/** The state report `ep`'s window held for each sport (its markers' fixed start for that sport), else the start of the week it opened in. */
function heldOf(program,ep){
 const k=weekOfDay(program,ep.wellbeing.startDate),of=s=>{for(const x of program.weeks){const m=marksOf(x,ep.eventId,'WINDOW').find(a=>a.fixed?.[s]);if(m)return clone(m.fixed[s]);}return fixedState(program.stateTrace[k][sportKey(s)]);};
 return {run:of('RUN'),strength:of('STRENGTH')};
}
/**
 * The weekly review of a week the open reports mark (C-Q05-4, returnLadder.transitionRule; V1CP Fix-Forward NB-1, SSCTR-FF-Q3): the check comes first
 * (episodeCheck; the review no longer refuses 'improved' inside a window, C-FF3-3). A condition answered improved here ends with the reviewed plan
 * week (its rung holds that week's remaining days): a sport whose conditions are all answered starts its return next week, in whole weeks; a sport with
 * conditions left runs on at their rungs. In the return each sport leaves its rung only after a whole plan week at it executed as planned with no
 * adverse or conflicting response; otherwise its rung repeats (episodeLadder). The weekly review's own rule then decides next week for every sport.
 */
function episodeWeekly(ctx){
 const {program,w,review}=ctx,eps=openEpisodes(ctx).filter(ep=>marksOf(program.weeks[w],ep.eventId).length||missedLadderWeek(ctx,ep,w));if(!eps.length)return null;
 const replay=replayOf(ctx,WELLBEING_CHECKED,review.wellbeingCheck,'check');if(replay)return replay;
 const c=episodeCheck(ctx,eps,{weekly:true});if(c.decision)return c.decision;
 const {fact,cx,needRest}=c,{back,part}=checkMoves(c),say=x=>x.toLowerCase().replace(/_/g,' ');
 let view=program;const said=[];
 if(w+1<program.weeks.length){
  const next=program.weeks[w+1].startDate;
  for(const u of part)view=markSport(cx,view,u.E,u.s,next,heldOf(program,u.E)[sportKey(u.s)]);
  said.push(...part.map(u=>`${sayS(u.s)}: what you reported (${unresolvedOf(cx,u.E,u.s).map(x=>say(x.condition)).join(', ')}) still holds until you tell us it has passed or clearly improved`));
  for(const E of [...new Set(back.map(u=>u.E))]){
   const sports=back.filter(u=>u.E===E).map(u=>u.s),speed=c.speed??speedOf(ctx,E),held=heldOf(program,E),plans={},lists={};
   for(const s of sports){const p=sportPlan(cx,E,s,speed,next);plans[s]=p;lists[s]=ladderSteps(ctx.sk.op.return,p,held,s);}
   view=withLadder(cx,view,E,{k:w+1,day:next,lists});said.push(returnReason(ctx,speed,plans));
  }
 }
 for(const E of eps){const out=episodeLadder(cx,view,E);if(out){view=out.view;if(out.said)said.push(out.said);}}
 // A need to rest not improved that holds every sport, with nothing else moving, is its persistence route (the break or a new plan); otherwise the
 // review goes on for the other sports, with that route offered.
 if(needRest.length&&view===program&&ctx.programmedSports.every(s=>needRest.includes(s)))return persistenceRoute(['NEED_REST'],fact,'NOT_IMPROVED');
 const g=weeklyReview({...ctx,program:view},{mustPropose:view!==program});
 if(g.status==='CLINICAL_HUMAN_REQUIRED'||g.action==='ASK')return g;
 return {...g,reason:[...said,g.reason].filter(Boolean).join('; '),recordFact:fact,recordAlways:true,...(needRest.length?{offers:[...(g.offers??[]),needRestOffer(needRest)]}:{})};
}
/**
 * A report's ladder week at its weekly review (returnLadder.transitionRule), per sport (NB-1: each sport returns on its own): a sport leaves its rung
 * only after a whole plan week at it executed as planned with no adverse or conflicting response; otherwise its rung repeats (no debt) and the later
 * steps move one week; repeated adverse responses lower the start the return holds (the existing regression). V1CP Fix-Forward NB-4 (SSCTR-V1CPI-04 as
 * ruled): an earlier ladder week with no check of its own counts as not executed: its rung repeats from next week (this week's sessions are behind
 * it). SSCTR-V1CPR-04: a repeat already recorded for a week is never added again. A report during a ladder moves the sport into its own window
 * (chainedReport), so no report holds a ladder step here. Null when the report has nothing to do this week.
 */
function episodeLadder(ctx,view,ep){
 const {program,w}=ctx,miss=missedLadderWeek(ctx,ep,w),said=[];let out=view;
 if(miss&&w+1<program.weeks.length){out=restartLadder(ctx,out,ep,miss,w+1);said.push(missedSaid(program,miss,'next week'));}
 const ms=marksOf(program.weeks[w],ep.eventId,'LADDER');
 if(!ms.length)return said.length?{view:out,said:said.join('; ')}:null;
 const {gates}=weeklyGates(program,ctx.sk,w,ctx.ev,ctx.ledger,ctx.asOf,{base:ctx.base}),runKeys=new Set(Object.values(RUN_GATE_ROLE));
 const regress=s=>Object.entries(gates).some(([key,g])=>g==='REGRESS'&&(runKeys.has(key)?'RUN':'STRENGTH')===s);
 const lists=stepsFrom(out,ep,w),moved=[];
 for(const s of Object.keys(lists)){
  const m=ms.find(a=>a.rungs?.[s]);if(!m||m.startDate>program.weeks[w].startDate||miss?.sports.includes(s))continue;
  const ex=executionOf(ctx,program.weeks[w].sessions.filter(x=>x.sport===s));
  if(ex.all&&!regress(s))continue;
  if(lists[s][1]?.repeatOf===w)continue;
  const cur=lists[s][0];let again={...cur,start:cur.start==='FIXED'?'FIXED':'REPEAT',repeatOf:w},l=lists[s];
  // The existing repeated-adverse regression applies: the start the return holds for this sport becomes the regressed one.
  if(regress(s)){const e=evidenceStart(ctx,{week:program.weeks[w],start:ctx.base},ctx.sk.at(w+1)??ctx.sk,{gates});again={...cur,start:'FIXED',fixed:fixedState(s==='RUN'?e.runState:e.strengthState),repeatOf:w};l=l.map((st,j)=>j>0&&st.start==='FIXED'&&st.rung!=='M'?{...st,fixed:again.fixed}:st);}
  out=withLadder(ctx,out,ep,{k:w,day:m.startDate,lists:{[s]:[{...l[0],partial:true},again,...l.slice(1)]},easySlot:false});moved.push(s);
 }
 if(moved.length)said.push(`${moved.map(sayS).join(' and ')}: this week was not done as planned, so its step repeats next week (no debt)`);
 return {view:out,said:said.join('; ')||null};
}
// ---------- V1CP F08 checks before any handler (SSCTR-V1CP C-Q05-4; Q07) ----------
/** Ends Situation 1 markers and earlier readiness holds from `day`: later weeks lose them; this week's keep their start for the record and stop
 * changing sessions. A readiness restart or a declared break's return supersedes the episode (C-Q05-6: never converted into each other). */
function endF08Marks(program,w,day,by,episode=null,sports=null){
 const eps=episode?new Set([episode]):new Set(program.weeks.flatMap(x=>(x.adaptations??[]).filter(a=>a.kind==='WELLBEING_REDUCTION').map(a=>a.episode))),mine=a=>episode?['WELLBEING_REDUCTION','SHORT_RETURN_EASY'].includes(a.kind)&&a.episode===episode:['WELLBEING_REDUCTION','RETURN_HOLD','RACE_IN_RETURN'].includes(a.kind)||a.kind==='SHORT_RETURN_EASY'&&eps.has(a.episode);
 if(!(episode&&sports))return {...program,weeks:program.weeks.map((x,k)=>{if(k<w||!x.adaptations?.some(mine))return x;const list=k>w?x.adaptations.filter(a=>!mine(a)):x.adaptations.map(a=>mine(a)&&a.kind!=='SHORT_RETURN_EASY'?{...a,endDate:onDate(day,-1),endedBy:by,hold:{}}:a).filter(a=>!(a.kind==='SHORT_RETURN_EASY'&&eps.has(a.episode)));const y={...x};if(list.length)y.adaptations=list;else delete y.adaptations;return y;})};
 // V1CP Fix-Forward NB-1: only `sports` leave the episode: later weeks drop them from its markers, this week's keep their start for the record (ended);
 // the running easy slot goes with running. The episode keeps every other sport, with its own window, wait, ladder and check.
 const pick=(o,keep)=>o?Object.fromEntries(Object.entries(o).filter(([s])=>keep.includes(s))):o,part=(a,keep)=>({...a,rungs:pick(a.rungs,keep),...(a.starts?{starts:pick(a.starts,keep),fixed:pick(a.fixed,keep)}:{}),hold:pick(a.hold,keep),...(a.repeatOf?{repeatOf:pick(a.repeatOf,keep)}:{})});
 return {...program,weeks:program.weeks.map((x,k)=>{if(k<w||!x.adaptations?.some(mine))return x;const list=[];
  for(const a of x.adaptations){
   if(a.kind==='SHORT_RETURN_EASY'&&a.episode===episode){if(!sports.includes('RUN'))list.push(a);continue;}
   if(a.kind!=='WELLBEING_REDUCTION'||a.episode!==episode||a.endedBy){list.push(a);continue;}
   const all=Object.keys(a.rungs??{}),take=all.filter(s=>sports.includes(s)),keep=all.filter(s=>!sports.includes(s));
   if(!take.length){list.push(a);continue;}
   if(keep.length)list.push(part(a,keep));
   if(k===w)list.push({...part(a,take),endDate:onDate(day,-1),endedBy:by,hold:{}});
  }
  const y={...x};if(list.length)y.adaptations=list;else delete y.adaptations;return y;})};
}
/** The readiness restart in force (Q07: S6): the latest decision that restarted sports from a readiness declaration. */
function restartInForce(ctx){
 const d=[...ctx.program.decisions].reverse().find(x=>x.readinessRecord||x.interruption?.restart==='READINESS_DECLARED');if(!d)return null;
 const rec=d.readinessRecord??d.interruption;return {eventId:d.eventId,day:localDate(d.asOf,ctx.program.timezoneOffsetMinutes??0),sports:rec.restarted??[]};
}
const returningS6=(state,s)=>s==='RUN'?['RETURN','RESTART'].includes(state?.run?.mode):returning(state,'STRENGTH',null);
/**
 * Before a handler: the weekly review of a week a Situation 1 episode marks is that episode's review (episodeWeekly). While an episode is open, or
 * a readiness restart is still returning, a session of an affected sport reported adverse or conflicting since the last check asks the warning
 * signs and the exercise-response items first (C-Q05-4; Q07 modification 2: never only held), and so does each weekly review of the restart.
 * Any yes routes to the clinical hold; all no lets the handler decide, with the check recorded.
 */
function withF08Checks(ctx,kind){
 const handler=HANDLERS[kind]??weeklyReview;
 if(ctx.v1&&['NOT_FEELING_100','WELLBEING_CHECK'].includes(kind))return temporaryReductionOutsideV1(ctx,kind);
 if(['NOT_FEELING_100','READINESS_DECLARATION','WELLBEING_CHECK','RETURN_AFTER_PAUSE','RECOVERED'].includes(kind))return handler(ctx);
 const weekly=['WEEKLY_REVIEW','PARTIAL_SESSION'].includes(kind)&&!ctx.ev.pending;
 if(weekly){const e=episodeWeekly(ctx);if(e)return e;}
 const g=f08Guard(ctx,{weekly});
 if(g?.decision)return g.decision;
 // V1CP Fix-Forward CF-1 (SSCTR-V1CPI-08, I-09 as modified): a readiness restart's held first step counts executed weeks.
 const shift=weekly&&kind==='WEEKLY_REVIEW'?restartHoldShift(ctx):null;
 const h=shift?(d=>d.status==='CLINICAL_HUMAN_REQUIRED'||d.action==='ASK'?d:{...d,reason:[shift.said,d.reason].filter(Boolean).join('; ')})(weeklyReview({...ctx,program:shift.view},{mustPropose:true})):handler(ctx);
 return g?.fact&&!h.recordFact?{...h,recordFact:g.fact,recordAlways:true}:h;
}
/**
 * V1CP Fix-Forward CF-1 (SSCTR-V1CPI-08, I-09 as modified): a readiness restart holds its first step one more executed week. When a week holding the
 * restart's entry or its repeat was not executed as planned for a restarted sport and the next week repeats the entry, that next week holds too and the
 * week after it repeats the entry: the restart always gives one more executed entry week than the class recipe. Once per week (the repeat records
 * the week it follows), so a second review of the same week adds nothing. Null when nothing moves.
 */
function restartHoldShift(ctx){
 const {program,w}=ctx,cur=(program.weeks[w]?.adaptations??[]).filter(a=>a.kind==='RETURN_HOLD'&&a.starts&&!a.endedBy);if(!cur.length||w+2>=program.weeks.length)return null;
 const ep=cur[0].episode,next=(program.weeks[w+1]?.adaptations??[]).find(a=>a.kind==='RETURN_HOLD'&&a.episode===ep&&!a.endedBy&&a.starts);
 if(!next||(program.weeks[w+2]?.adaptations??[]).some(a=>a.kind==='RETURN_HOLD'&&a.episode===ep&&a.repeatOf===w))return null;
 const sports=Object.keys(cur[0].starts).filter(s=>next.starts[s]==='REPEAT'&&!executionOf(ctx,program.weeks[w].sessions.filter(x=>x.sport===s)).all);if(!sports.length)return null;
 const weeks=program.weeks.map((x,k)=>k===w+1?{...x,adaptations:x.adaptations.map(a=>a===next?{...a,hold:{...(a.hold??{}),...Object.fromEntries(sports.map(s=>[s,true]))}}:a)}:k===w+2?{...x,adaptations:[...(x.adaptations??[]),adaptation(ctx,'RETURN_HOLD',{episode:ep,starts:Object.fromEntries(sports.map(s=>[s,'REPEAT'])),hold:{},repeatOf:w})]}:x);
 return {view:{...program,weeks},said:`${sports.map(sayS).join(' and ')}: your first week back was not done as planned, so it repeats once more before the first step (no debt)`};
}
function f08Guard(ctx,{weekly}){
 const {program,w,review,asOfLocal}=ctx,eps=openEpisodes(ctx),rs=eps.length?null:restartInForce(ctx);
 if(!eps.length&&!(rs&&rs.sports.some(s=>returningS6(ctx.base,s))))return null;
 // NB-1: every open episode is watched; one check answers them all (the union of their items).
 const groups=eps.length?eps.map(ep=>({id:ep.eventId,sports:ep.wellbeing.sports,from:ep.wellbeing.startDate})):[{id:rs.eventId,sports:rs.sports,from:rs.day}];
 const lastOf=id=>(eps.length?checksFor(ctx,id):(ctx.f08??[]).filter(x=>x.fact===WELLBEING_CHECKED&&x.episode===id)).map(x=>x.declaredAt).sort().at(-1)??null;
 const adverseIn=g=>{const last=lastOf(g.id),ids=new Set(sessionsIn(program,g.sports,g.from,asOfLocal).map(s=>s.id));return (ctx.fullLedger??ctx.ledger).some(o=>ids.has(o.sessionId)&&!o.conflicted&&['ADVERSE','CONFLICTING'].includes(kindOf(o))&&(!last||Date.parse(o.provenance?.firstRecordedAt??o.observedAt)>Date.parse(last)));};
 const adverse=groups.some(adverseIn);
 if(!adverse&&!(weekly&&rs))return null;
 const sports=[...new Set(groups.flatMap(g=>g.sports))],done=adverse||executionOf(ctx,program.weeks[w].sessions.filter(s=>sports.includes(s.sport))).done,conds=[...new Set(eps.flatMap(ep=>condsOf(ctx,ep)))];
 const r=readCheck(review.wellbeingCheck,eps.length?{condition:conds[0],signs:signsOfConds(conds),xsigns:exerciseSignsOfConds(conds),exercise:true}:{condition:null,exercise:done,signs:READINESS_SIGNS.slice(0,9),xsigns:Object.values(EXERCISE_SIGNS)});
 const kind=adverse?'ADVERSE_SESSION':'RESTART_WEEK',primary=groups.at(-1).id,kinds=groups.length>1?Object.fromEntries(groups.map(g=>[g.id,kind])):null;
 if(r.clinical)return {decision:{...r.clinical,recordFact:checkFact(program,review,ctx.asOf,primary,{signsYes:r.clinical.warningSigns},kind,kinds),recordAlways:true}};
 if(r.ask)return {decision:{...r.ask,reason:(adverse?'A session was reported as not going well: ':'While your restart continues: ')+r.ask.reason[0].toLowerCase()+r.ask.reason.slice(1)}};
 return (ctx.f08??[]).some(x=>x.eventId===review.event.id)?{}:{fact:checkFact(program,review,ctx.asOf,primary,r.value,kind,kinds)};
}
// ---------- V1CP F08 Situation 2 (DR-148; PCG-V1CP-F08 RC-08..RC-15; SSCTR-V1CP decision): the athlete's readiness declaration ----------
/** The first day without `sport` before `day`: the day after its last executed session on the record, else the program start. */
function firstDayWithout(ctx,sport,day){
 const tz=ctx.program.timezoneOffsetMinutes??0,last=(ctx.fullLedger??ctx.ledger).filter(o=>!o.conflicted&&o.context?.sessionId&&String(o.context.sessionType??'').startsWith(sport+':')&&(o.actual?.completed===true||Number(o.actual?.minutes)>0)).map(o=>o.localDate??localDate(o.observedAt,tz)).filter(d=>d<day).sort().at(-1);
 return last?onDate(last,1):ctx.program.startDate;
}
/** The V1CP holds a later declaration can end: a sport held, and strength restrictions, recorded on the weeks from this one. */
const v1HoldsOf=(program,w)=>(program.weeks[w]?.adaptations??[]).filter(a=>a.kind==='SPORT_HELD'||a.kind==='STRENGTH_RESTRICTION');
/** Adds an open-ended adaptation to every week from `from` on, replacing the earlier ones of the same kinds (a newer declaration supersedes). */
const withOpenAdaptations=(program,w,list)=>({...program,weeks:program.weeks.map((x,k)=>{if(k<w)return x;const kept=(x.adaptations??[]).filter(a=>a.kind!=='SPORT_HELD'&&a.kind!=='STRENGTH_RESTRICTION'),y={...x};const all=[...kept,...clone(list)];if(all.length)y.adaptations=all;else delete y.adaptations;return y;})});
/**
 * Situation 2 (DR-148): the athlete's readiness declaration, per sport, after a clinical hold. It is bound to every hold on record (the clinical
 * continuation and the clinical-cause episodes no return applied), needs every item answered and a current screen dated today, and opens a
 * conservative sporting restart: never a clearance, and the episode's clinical cause stays on record (RC-02). Each sport declared ready restarts by
 * the existing return recipe of its own stop (R6-NONCLINICAL-RETURN), counted from the day after its last executed session, with no current
 * demonstration; a sport not declared ready stays held; restrictions from the closed vocabulary are hard caps (RC-09). An incomplete declaration
 * keeps the hold. With no clinical hold, a later declaration releases a held sport or ends a restriction (the restricted scope restarts by the same
 * rules, never at prior loads). Any new sign returns to the clinical hold (the eligibility gate and the clinical screens, RC-10).
 */
function readinessRestart(ctx){
 const {program,sk,w,review,asOfLocal}=ctx,R=sk.op.return,tz=program.timezoneOffsetMinutes??0,N=program.weeks.length;
 const holds0=[...(ctx.holds?.continuation?[{kind:'CONTINUATION',...ctx.holds.continuation}]:[]),...(ctx.holds?.episodes??[]).map(e=>({kind:'EPISODE',...e}))],open=v1HoldsOf(program,w);
 const holds=[...holds0,...(ctx.holds?.record??[]).filter(h=>!holds0.some(x=>x.eventId===h.eventId)).map(h=>({kind:'RECORD',...h}))];
 const replay=replayOf(ctx,READINESS_DECLARED,review.readiness,'declaration');if(replay)return replay;
 const g=readinessChecks(ctx,holds,open);if(g.decision)return g.decision;
 const {v,ready}=g,heldNow=new Set(open.filter(a=>a.kind==='SPORT_HELD').map(a=>a.sport));
 // The sports that restart: every ready sport after a clinical hold; after an earlier declaration, the sports it held, and strength when a
 // restriction ends (its restricted rows restart by the same rules).
 const restrictedBefore=new Set(open.filter(a=>a.kind==='STRENGTH_RESTRICTION').flatMap(a=>a.regions??[])),restrictionsNow=new Set((v.sports.STRENGTH?.restrictions??[]).map(c=>c==='AVOID_LOWER_BODY_STRENGTH'?'LOWER':'UPPER'));
 const ended=[...restrictedBefore].filter(x=>!restrictionsNow.has(x));
 const restart=holds.length?ready:ready.filter(s=>heldNow.has(s)||s==='STRENGTH'&&ended.length);
 const prior=ctx.base??program.stateTrace[w],classes={},stops={};
 // Q07: never below MODERATE after a clinical hold (no SHORT resume): every readiness restart follows one.
 const order=['SHORT','MODERATE','LONG'],floor=1;
 // V1CP Fix-Forward CF-1 (SSCTR-V1CPI-09, I-10 as modified): a restriction that ends restarts its region from that region's own stop: the day after the
 // last executed session holding a row of the region, else the restriction's start. It is recorded and stated; the doses stay the entry rows, then D49.
 const regionRestart=!holds.length&&!heldNow.has('STRENGTH')&&ended.length>0,inRegion=id=>ended.includes(catalogueEntry(id)?.region);
 const regionStart=()=>{const byId=new Map(program.weeks.flatMap(x=>x.sessions).map(x=>[x.id,x])),last=(ctx.fullLedger??ctx.ledger).filter(o=>!o.conflicted&&(o.actual?.completed===true||Number(o.actual?.minutes)>0)&&((byId.get(o.context?.sessionId??o.sessionId)?.prescription?.exercises??[]).some(e=>inRegion(e.id))||(Array.isArray(o.actual?.exercises)?o.actual.exercises:[]).some(e=>inRegion(e?.id)))).map(o=>o.localDate??localDate(o.observedAt,tz)).filter(d=>d<asOfLocal).sort().at(-1);
  return last?onDate(last,1):open.filter(a=>a.kind==='STRENGTH_RESTRICTION').map(a=>a.from).filter(Boolean).sort()[0]??firstDayWithout(ctx,'STRENGTH',asOfLocal);};
 for(const s of restart){const region=s==='STRENGTH'&&regionRestart,start=region?regionStart():firstDayWithout(ctx,s,asOfLocal),days=Math.max(1,dayGap(start,asOfLocal));stops[s]={start,end:onDate(asOfLocal,-1),days,...(region?{regions:[...ended].sort()}:{})};const c=Math.max(order.indexOf(returnClass(R,days)),floor);classes[s]=order[Math.min(2,c+(v.returnSpeed==='CONSERVATIVE'?1:0))];}
 const entryOf=s=>returnEntry(R,classes[s],prior,null);
 // A restriction that ends restarts its own region by the return recipe (entry dose, D49), never at prior loads; the other rows keep their doses (Q07).
 const regionOnly=!holds.length&&!heldNow.has('STRENGTH')&&ended.length>0;
 const runState=restart.includes('RUN')?entryOf('RUN').runState:clone(prior.run),strengthState=!restart.includes('STRENGTH')?clone(prior.strength):regionOnly?{...clone(prior.strength),entryRegions:[...ended].sort(),exercises:Object.fromEntries(Object.entries(prior.strength.exercises).map(([id,ex])=>[id,ended.includes(catalogueEntry(id)?.region)?startStrengthReturn(clone(ex)):clone(ex)]))}:entryOf('STRENGTH').strengthState;
 // The holds that stay: a sport not declared ready, and restrictions (from today, on every week ahead).
 // V1CP Fix-Forward NB-2 (SSCTR-FF-Q2 (a)): while running restarts, a race is the athlete's own event (RACE_IN_RETURN, composition).
 const notReady=ctx.programmedSports.filter(s=>!v.sports[s]?.ready),list=[...(restart.includes('RUN')?[adaptation(ctx,'RACE_IN_RETURN',{episode:review.event.id,from:asOfLocal})]:[]),...notReady.map(s=>adaptation(ctx,'SPORT_HELD',{sport:s,from:asOfLocal})),...(restrictionsNow.size?[adaptation(ctx,'STRENGTH_RESTRICTION',{regions:[...restrictionsNow].sort(),from:asOfLocal})]:[])];
 let base=withOpenAdaptations(endF08Marks(program,w,asOfLocal,review.event.id),w,list);
 // Re-entry this week when at least two sessions are still ahead, else next week, as a return (the sessions ahead this week wait).
 const ahead=ctx.ahead,futureThisWeek=program.weeks[w].sessions.filter(s=>s.prescription&&ahead(s)).length,fromWeek=futureThisWeek>=2||w+1>=N?w:w+1;
 if(restart.length&&fromWeek===w+1){const a=adaptation(ctx,'RETURN_WAIT',{episode:review.event.id,past:program.weeks[w].sessions.filter(s=>s.date===asOfLocal&&!ahead(s)).map(s=>s.id)});base={...base,...adaptThisWeek(ctx,base,w,waitSessions({...ctx,sk:ctx.skw},base.weeks[w].sessions,a),a)};}
 // The first step held one more executed week applies to a sport declared ready; a region whose restriction ends restarts by its own recipe.
 if(restart.length){const h1=fromWeek+1<N&&!regionOnly,own={RUN:runState,STRENGTH:strengthState},fixed=Object.fromEntries(restart.map(s=>[s,fixedState(own[s])])),starts=Object.fromEntries(restart.map(s=>[s,'FIXED'])),hold=h1?Object.fromEntries(restart.map(s=>[s,true])):{};
  base={...base,weeks:base.weeks.map((x,k)=>k===fromWeek?{...x,adaptations:[...(x.adaptations??[]),adaptation(ctx,'RETURN_HOLD',{episode:review.event.id,starts,fixed,hold})]}:h1&&k===fromWeek+1?{...x,adaptations:[...(x.adaptations??[]),adaptation(ctx,'RETURN_HOLD',{episode:review.event.id,starts:Object.fromEntries(restart.map(s=>[s,'REPEAT'])),hold:{}})]}:x)};}
 const by={eventId:review.event.id,asOf:ctx.asOf},earliest=Object.values(stops).map(x=>x.start).sort()[0]??asOfLocal;
 const next=composeWeeks(ctx,base,{ownStart:true,fromWeek,start:{runState,strengthState},startAuthority:anchoredStart(WEEK_START.RETURN_ENTRY,by),completedRuns:ctx.completedRuns,returnDay:asOfLocal,evidence:evidenceRule(ctx),declared:[{start:earliest,end:onDate(asOfLocal,-1)}]});
 if(next.ask)return askOf(next);
 const cls=Object.values(classes).sort((a,b)=>order.indexOf(b)-order.indexOf(a))[0]??null;
 // V1CIB CF-OBS-1: a nonclinical break kept on record while the hold stood is applied by this restart too (its days are in the restart's stops): the
 // restart is recorded as that break's return, so no later review re-enters from it again over the restart's held first step.
 const episode=holds.find(h=>h.kind==='EPISODE')?.identity??(holds.length?ctx.keptBreak?.identity:null)??null,record={restart:'READINESS_DECLARED',cause:'CLINICAL',nonclinical:false,returnSpeed:v.returnSpeed,readiness:{eventId:review.event.id,sports:clone(v.sports)},holds:clone(holds),classBySport:clone(classes),stops:clone(stops),restarted:clone(restart),held:clone(notReady),restrictions:[...restrictionsNow].sort(),endedRestrictions:ended.sort()};
 // After a clinical-cause episode the restart is recorded as that episode's return (the record's declarations are then applied history, never read
 // again as an open clinical break), with its clinical cause kept; otherwise it is a restart decision of its own.
 const decision=episode?{action:'REESTABLISH',interruption:{days:Math.max(...Object.values(stops).map(x=>x.days),1),class:cls,startDate:earliest,endDate:onDate(asOfLocal,-1),episode,relation:'READINESS',basis:'READINESS_DECLARED',revision:1,inputHash:hash(review.readiness),entry:{run:clone(runState),strength:clone(strengthState)},...record}}:{action:'READINESS_RESTART',readinessRecord:record};
 const proposal=finishProposal(program,sk,next,{eventId:review.event.id,asOf:ctx.asOf,...decision,fromWeek,horizonsConsidered:HORIZONS});
 const say=s=>s==='RUN'?'running':'strength',cl=c=>(c==='SHORT'?'the last completed doses, no step until you have done them':c==='MODERATE'?`a lighter entry and ${R.moderateStepsToPrior} conditional steps back`:'a restart from your current capacity, previous doses only as a ceiling')+(regionOnly?'':', its first week repeated once');
 const reason=`You told us you are ready to train again${notReady.length?` for ${ready.map(say).join(' and ')}`:''}: ${restart.map(s=>`${stops[s].regions?`strength's ${stops[s].regions.map(x=>x.toLowerCase()).join(' and ')}-body rows restart after ${stops[s].days} day${stops[s].days>1?'s':''} without them`:`${say(s)} restarts after ${stops[s].days} day${stops[s].days>1?'s':''} without it`}, with ${cl(classes[s])}`).join('; ')||'nothing restarts'}${notReady.length?`; ${notReady.map(say).join(' and ')} stays held until you tell us you are ready`:''}${restrictionsNow.size?`; strength leaves out the ${[...restrictionsNow].map(x=>x.toLowerCase()).join(' and ')} body rows until you tell us the restriction ended`:''}. This is your own statement; the app makes no medical judgment. If a warning sign appears, stop and seek a professional assessment`;
 return {action:decision.action,reason,proposal,readinessRestart:{eventId:review.event.id,holds:holds.map(h=>h.kind)},recordFact:readinessFact(program,review,ctx.asOf,v,holds.map(h=>({kind:h.kind,eventId:h.eventId??null,identity:h.identity??null}))),
  counterfactuals:[counter('HOLD','HOLD',false,'Holding a sport the athlete declared ready, with a current screen answered no, leaves no legitimate way back (DR-148)'),counter('RESTORE_PRIOR','RESTORE',false,'Prior doses come back only through executed return steps, never at once'),counter('READINESS_RESTART','REESTABLISH',true,'A conservative restart per sport from the declaration',{selected:true})],
  horizons:{H0_SESSION:'Ready sports restart at the return entry',H1_WEEK:'Held sports and restricted rows stay out',H2_BLOCK:'Return steps follow executed evidence',H3_GOAL_EVENT:'The goal is unchanged'},nextObservation:'Report each session; if a warning sign appears, stop and seek a professional assessment'};
}
/**
 * The checks a readiness declaration passes before it opens a restart from a clinical hold (moved unchanged out of readinessRestart by AMENDMENT-10,
 * #201, so the declaration after the plan's last day passes the same ones): its own signs and answers (readReadiness), the hold it names on record,
 * a current screen answered today after the latest hold, and a sport declared ready. {decision} when the hold is kept (or there is nothing to
 * restart), else {v,ready}.
 */
function readinessChecks(ctx,holds,open){
 const {review,asOfLocal}=ctx,tz=ctx.program.timezoneOffsetMinutes??0;
 const r=readReadiness(review.readiness,{programmed:ctx.programmedSports});
 const hold=(reason,missingInputs=[])=>({decision:{action:'CLINICAL_HUMAN_REQUIRED',status:'CLINICAL_HUMAN_REQUIRED',reason,missingInputs}});
 if(r.clinical)return {decision:r.clinical};
 if(r.ask)return holds.length?hold('To restart training, '+r.ask.reason[0].toLowerCase()+r.ask.reason.slice(1)+'; until then no training is planned and your record keeps being kept',r.ask.missingInputs):{decision:r.ask};
 if(!holds.length&&!open.length)return {decision:{action:'KEEP',reason:'No clinical hold, held sport or restriction is on record: there is nothing to restart. If you stopped training for a while, report the stop as a break',counterfactuals:[counter('KEEP','KEEP',true,'Nothing to restart',{selected:true})]}};
 // The screening answers must be today's: a declaration is valid forward from its own current screen (RC-08; Q4-c).
 // SEC-V1CPI-09, QRE-V1CP-13: a declaration that names a hold names one on record.
 // V1CP Fix-Forward QRE-V1CPR-07 (SEC-V1CPI-09 residual): a named hold matches on every key the declaration names (an absent key never matches an absent one).
 const names=hold=>h=>(hold.eventId===undefined||h.eventId===hold.eventId)&&(hold.episodeId===undefined||h.identity===hold.episodeId);
 if(r.value?.hold&&!holds.some(names(r.value.hold)))return holds.length?hold('The hold this declaration names is not on record: send it for the hold you are returning from',['readiness.hold']):{decision:{action:'ASK',reason:'The hold this declaration names is not on record',missingInputs:['readiness.hold']}};
 // SEC-V1CPI-07: the screen is today's by the program's clock, and answered after the latest hold opened.
 // V1CIB: the latest standing hold by the shared predicate (an erasure marker included, SEC-V1CPI-06).
 const assessed=review.eligibility?.assessedAt,holdAt=standingHolds(ctx.f08??[]).holds.map(x=>x.declaredAt).sort((a,b)=>Date.parse(a)-Date.parse(b)).at(-1)??null;
 const afterHold=!holdAt||(typeof assessed==='string'&&assessed.includes('T')&&utcTimestamp(assessed)?Date.parse(utcTimestamp(assessed))>Date.parse(holdAt):screenDayOf(assessed,tz)>localDate(holdAt,tz));
 if(holds.length&&!afterHold&&screenDayOf(assessed,tz)===asOfLocal)return hold('Answer the screening questions again now, after the hold: a screen answered before it cannot answer it',['eligibility.assessedAfterHold']);
 if(screenDayOf(review.eligibility?.assessedAt,tz)!==asOfLocal)return holds.length?hold('To restart training, answer the screening questions today; until then no training is planned',['eligibility.assessedToday']):{decision:{action:'ASK',reason:'Answer the screening questions today with this declaration',missingInputs:['eligibility.assessedToday']}};
 const v=r.value,ready=ctx.programmedSports.filter(s=>v.sports[s]?.ready);
 if(!ready.length)return holds.length?hold('No sport is declared ready: the hold continues, and your record keeps being kept. Tell us when you are ready, sport by sport'):{decision:{action:'KEEP',reason:'No sport is declared ready: the held sports stay held'}};
 return {v,ready};
}
/**
 * AMENDMENT-10 (#201; SSCTR-I161-R2 C7, QRE P1-1): a readiness declaration after the plan's last day, with a clinical hold on record (`holds`, read as
 * the readiness restart reads them; never empty here). The plan has ended, so nothing is planned on it: the declaration passes the readiness
 * restart's own checks (readinessChecks: signs, every answer, the hold it names, a screen answered today after the hold, a sport declared ready) and
 * is recorded (READINESS_DECLARED, bound to the holds), which releases them; the new plan (restartIntake) reads it and applies the floor after a
 * clinical hold (C-Q08-2: restart.minimumClass MODERATE, the restrictions in force, the sports not declared ready left out). Only the declaration
 * releases: time or a new plan alone never does. Any check that fails keeps the hold, as on a day of the plan. No new clinical rule.
 */
function readinessAfterPlan(ctx,holds){
 const {program,review}=ctx;
 const replay=replayOf(ctx,READINESS_DECLARED,review.readiness,'declaration');if(replay)return replay;
 const g=readinessChecks(ctx,holds,[]);if(g.decision)return g.decision;
 const {v,ready}=g,notReady=ctx.programmedSports.filter(s=>!v.sports[s]?.ready),restrictions=ready.includes('STRENGTH')?[...new Set((v.sports.STRENGTH?.restrictions??[]).map(c=>c==='AVOID_LOWER_BODY_STRENGTH'?'lower':'upper'))].sort():[];
 const reason=`You told us you are ready to train again${notReady.length?` for ${ready.map(sayS).join(' and ')}`:''}. Your plan has ended, so nothing is planned on it: your declaration is recorded, and the new plan you make next starts from it, with a conservative entry as after any clinical hold${notReady.length?`; ${notReady.map(sayS).join(' and ')} stays out until you tell us you are ready`:''}${restrictions.length?`; strength leaves out the ${restrictions.join(' and ')} body rows until you tell us the restriction ended`:''}. This is your own statement; the app makes no medical judgment. If a warning sign appears, stop and seek a professional assessment`;
 return {status:'KEEP',action:'READINESS_RESTART',reason,readinessRestart:{eventId:review.event.id,holds:holds.map(h=>h.kind)},recordFact:readinessFact(program,review,ctx.asOf,v,holds.map(h=>({kind:h.kind,eventId:h.eventId??null,identity:h.identity??null}))),
  counterfactuals:[counter('HOLD','HOLD',false,'Holding a sport the athlete declared ready, with a current screen answered no, leaves no legitimate way back (DR-148)'),counter('RESTART_ON_ENDED_PLAN','REESTABLISH',false,'The plan has ended: a restart planned on it would plan days that are not in it'),counter('READINESS_RECORDED','KEEP',true,'The declaration is recorded; the new plan applies the restart floor after a clinical hold',{selected:true})]};
}
/**
 * The context of the weeks from `start` after a change of the canonical facts (`canonical` maps them: a schedule or goal change; `goals`
 * when the goal model follows) or of the athlete-specific arrangement evidence: phases (re-planned when the event or the goal kind changes),
 * blocks, templates and one arrangement per phase context of those weeks (R7-A.1 C2). {ask} when the new facts leave no arrangement.
 */
function contextAfter(ctx,base,start,{canonical:change=null,goals=false,athleteSeverity=null,trace},changeStart=start){
 const {program,authority}=ctx,cap=program.capability,canonical=change?change(clone(base.canonical)):base.canonical,goal=goals?buildGoalModel(canonical):base.goal;
 const phases=goal.run.event?.date!==base.goal.run.event?.date||goal.run.kind!==base.goal.run.kind?planPhases({...canonical,goals:{run:{kind:goal.run.kind},strength:{kind:goal.strength.kind},event:goal.run.event}},cap,authority.policy.operational):base.phases;
 // The phases are one timeline of weeks: every context takes them from the change's first week on, whichever weeks it is in force for.
 const mergedPhases={...phases,phases:[...base.phases.phases.slice(0,changeStart),...phases.phases.slice(changeStart)]},blocks=blocksFrom(mergedPhases.phases,goal.priorityByPhase);
 // Templates from the bound catalog; exercises already in use are kept for continuity (catalog selection order) and the novice variant
 // is rebuilt with them (B0-C08).
 const knownOnly=!allows(authority,'R6-LOAD-ESTABLISHMENT'),established=Object.keys((ctx.base??program.stateTrace[ctx.w])?.strength?.exercises??{}),rep=authority.repertoire;
 const templates=strengthTemplates(canonical,goal,{knownOnly,auth:rep,established});
 // The novice variant exists whenever the new context can be capped (B0-C08): also when a change raises the strength days above two before the
 // first block boundary (QE-R7B-05); whether a week is capped is the state's (densityCappedAt).
 const noviceTemplates=base.noviceTemplates||noviceDensityApplies({c:canonical,cap,repertoire:rep})?strengthTemplates(canonical,goal,{knownOnly,auth:rep,established,capped:true}).map(t=>({...t,densityCapped:true})):null;
 const view={...program,canonical,goal,phases:mergedPhases,blocks,templates,noviceTemplates,arrangementSessions:{}};delete view.contextBefore;
 const sk=skeletonOf(view,authority),severityAuthority=allows(authority,'R6-HYBRID-ARRANGEMENT'),contexts=[...new Set(mergedPhases.phases.slice(start).map((p,i)=>contextOf(mergedPhases.phases,start+i)))],arrangementSessions={};
 const variants=contexts.flatMap(context=>[[context,false],...(noviceTemplates&&sk.noviceTemplates?[[context,true]]:[])]),cmpI11=severityAuthority&&allowsCandidate(rep,'B0-C11');
 for(const [context,capped] of variants){
  const key=capped?context+'@B0-C08':context;
  // A configuration not yet in use starts with its first exposure: the ranking sees it (CMP.I11; B0-C07 c7, B0-C06 c2) when a review re-plans.
  const candidates=arrangementCandidates(canonical,cap,goal,context,sk,capped?noviceTemplates:templates,{established:new Set(established)}),lead=goal.priorityByPhase[context]?.lead??goal.baseLead;
  const doseKey=doseKeyOf(program.weeks[ctx.w]?.sessions.find(s=>s.role==='QUALITY'));
  const pref=ctx.model?.purposeAllowed&&doseKey?preferredArrangement(ctx.model,candidates,{sessionType:'RUN:QUALITY',phaseClass:phaseClassOf(authority.policy,context,'EASY'),doseKey},{asOf:ctx.asOf}):null;
  const choice=chooseBalanced(candidates,{lead,temporaryPreference:canonical.schedule.temporaryPreference??goal.temporaryPreference,severityAuthority,cmpI11,hybrid:authority.policy.operational.hybrid,athleteSeverity,athleteEvidence:pref?.preferredId?pref:null,currentId:base.arrangementSessions?.[key]?.id??base.arrangementSessions?.[context]?.id??null,context:{eventPhase:EVENT_PHASES.includes(context),strengthDevelopment:goal.strength.development,runDevelopment:goal.run.development,runRole:goal.run.kind==='NONE'?'MAINTAIN':'PRIMARY',strengthRole:EVENT_PHASES.includes(context)||goal.strength.kind==='MAINTAIN'?'MAINTAIN':'PRIMARY'}});
  trace.traces[key]={basis:choice.basis,reason:choice.reason,selectedId:choice.selected?.id??null};
  if(capped&&(choice.askRequired||!choice.selected)){trace.traces[key].fallback='CONTEXT_ARRANGEMENT';continue;}
  trace.choices[key]=choice;
  if(choice.askRequired)return {ask:{action:'ASK',reason:'The new agenda creates a genuine run/strength trade-off; a temporary preference is needed',missingInputs:['schedule.temporaryPreference'],question:choice.question,counterfactuals:choice.counterfactuals.slice(0,8)}};
  if(!choice.selected)return {ask:{action:'ASK',reason:'No admissible arrangement for the new agenda',missingInputs:['schedule'],counterfactuals:choice.counterfactuals.slice(0,8)}};
  arrangementSessions[key]=choice.selected;
 }
 trace.contexts.push(...contexts);
 return {canonical,goal,phases:mergedPhases,blocks,templates,...(noviceTemplates?{noviceTemplates}:{}),arrangementSessions:{...base.arrangementSessions,...arrangementSessions}};
}
/**
 * V1CP A2 (QRE-P5H-F04, K-QRE-P5H-06; holdout shape R7D-H05 s4): the explicit last-week rule. A change re-planned from the week after this one
 * (a schedule, shift or goal change sent in the program's last week) has no week of this program to apply to: the current weeks keep their days,
 * shifts and doses, as for a change dated after the program, and the next program starts from the athlete's facts with the change. A session
 * this week can still be moved by reporting its day unavailable. Before, the re-plan read a week past the horizon and the review reached the error
 * path ("Malformed review facts").
 */
function lastWeekKeep(ctx,action){
 const what=action==='PREFERENCE_CHANGE'?'the new coaching choices apply':action==='REARRANGE_FUTURE_WEEKS'?'new chosen days or shifts apply':/GOAL|EVENT/.test(String(action??ctx.kind))||['GOAL_CHANGE','EVENT_DATE_CHANGE'].includes(ctx.kind)?'the new goal applies':'the change applies';
 return {action:'KEEP',reason:`This is the last week of the program: ${what} from the next week, and this program has no week after this one, so the current week keeps its days, shifts and doses; the next program starts from the athlete's facts with the change. To move one of this week's sessions, report its day as unavailable`,counterfactuals:[counter('KEEP','KEEP',true,'No week of this program falls after this one',{selected:true}),counter(action??'REPLAN','REPLAN',false,'Re-planning a week the program does not have is impossible; moving this week\'s sessions onto other days is the unavailable-day report')]};
}
/** Re-plans the weeks from `fromWeek` after an agenda, goal or learned-arrangement change: the new context from that week (C2), then the one
 * composition (C1–C6) with the same state machines. */
function rebuild(ctx,{canonical=null,goals=false,fromWeek=ctx.w+1,reason,action,athleteSeverity=null}){
 // V1CP A2 (QRE-P5H-F04, K-QRE-P5H-06): a change that re-plans from a week this program does not have keeps the current weeks (lastWeekKeep).
 if(fromWeek>=ctx.program.weeks.length)return lastWeekKeep(ctx,action);
 const {program,authority,review}=ctx,trace={traces:{},choices:{},contexts:[]};
 const changed=withContextChange(ctx,program,fromWeek,(base,start,changeStart)=>contextAfter(ctx,base,start,{canonical,goals,athleteSeverity,trace},changeStart));
 if(changed.ask)return changed.ask;
 const next=changed.program,sk=skeletonOf(next,authority),skn=sk.at(ctx.w+1)??sk;
 const gates=ctx.ev.pending?null:reviewGates(ctx).gates;
 const rebased=fromWeek===ctx.w+1?rebasedNext(program,ctx.w):null;
 // Next week's start follows the one rule (C3): a return's re-base; this week's evidence once it is complete; while it is under way, the
 // conditional plan of this week as planned (as every later week). From this week the composition applies the rule; from a later week the
 // re-plan starts where that week starts.
 // Each start carries its authority: the return's, this week's evidence (WEEK_EVIDENCE) or the conditional plan of this week as planned.
 const current=fromWeek===ctx.w+1&&!rebased&&!gates?weekAsPlanned(ctx,program,ctx.w):null,by={eventId:review.event.id,asOf:ctx.asOf};
 const start=fromWeek!==ctx.w+1?null:rebased?{runState:clone(rebased.run),strengthState:clone(rebased.strength)}:gates?evidenceStart(ctx,{week:program.weeks[ctx.w],start:ctx.base},skn,{gates}):conditionalNext(ctx,skn,ctx.w,current);
 const startAuthority=fromWeek!==ctx.w+1?null:rebased?program.weeks[ctx.w+1].startAuthority:gates?anchoredStart(WEEK_START.WEEK_EVIDENCE,by):projectedStart(current.week,by);
 // A change that reaches this week changes the context this week is entered under: this week is planned from the PlanningView of the changed
 // program (the transition into it under its new context, C2), the start every later decision reads too, so the order in which this change and
 // any other one arrive never changes the dose (decision authority closure, QE-R7ASC-04).
 const own=fromWeek===ctx.w?{...ctx,program:next,sk,evidence:undefined}:ctx;if(own!==ctx)own.base=planningBase(own);
 const projected=composeWeeks(own,next,{fromWeek,start,startAuthority,evidence:evidenceRule(own)});
 if(projected.ask)return askOf(projected);
 const disclosures=arrangementDisclosures(trace.choices),negotiation=[...(program.negotiation??[]).filter(n=>n.id!=='ARRANGEMENT_COST_DISCLOSED'||!trace.contexts.includes(n.context)),...disclosures];
 const fields={weeks:projected.weeks,stateTrace:projected.stateTrace,schedule:next.canonical.schedule,canonical:next.canonical,templates:next.templates,noviceTemplates:next.noviceTemplates??null,arrangementSessions:next.arrangementSessions,phases:next.phases,blocks:next.blocks,goal:next.goal,negotiation,contextBefore:next.contextBefore??null};
 // R7-C G02: a learned maintenance of the long run in next week's start (evidenceStart) is recorded as the long run's gate.
 const learned=start?.learned??null,applied=fromWeek===ctx.w+1?(learned?{...gates,LONG:'HOLD'}:gates):null;
 const proposal=finishProposal(program,sk,fields,{eventId:review.event.id,asOf:ctx.asOf,action,fromWeek,reason,arrangement:trace.traces,horizonsConsidered:HORIZONS,...(applied?{gates:applied}:{})});
 return {action,reason:learned?reason+'; '+learned.reason:reason,proposal,sk,gates:applied,disclosures,counterfactuals:[counter('KEEP','KEEP',false,'The current plan no longer fits the stated facts'),counter(action,action,true,reason,{selected:true,changeCount:changedSessions(program,proposal)})],horizons:horizonSummary(sk,program,proposal,{w:ctx.w,changed:changedSessions(program,proposal)}),...(learned?{learnedPatterns:[learned.pattern]}:{})};
}
/** A schedule change is validated like the intake: unique days 0–6, AM/PM shifts, 10–240 minutes, a long-run day among the run days (QRE-R6-08). */
function scheduleChangeErrors(ch,merged){
 const errors=[],dayList=v=>Array.isArray(v)&&v.every(d=>Number.isInteger(d)&&d>=0&&d<=6)&&new Set(v).size===v.length;
 for(const k of ['runDays','strengthDays'])if(ch[k]!==undefined&&!dayList(ch[k]))errors.push(k);
 for(const k of ['runTurn','strengthTurn'])if(ch[k]!==undefined&&ch[k]!==null&&!['AM','PM'].includes(String(ch[k]).toUpperCase()))errors.push(k);
 for(const k of ['runMinutes','strengthMinutes','longRunMinutes'])if(ch[k]!==undefined&&!(typeof ch[k]==='number'&&Number.isFinite(ch[k])&&ch[k]>=10&&ch[k]<=240))errors.push(k);
 if(ch.longRunDay!==undefined&&ch.longRunDay!==null&&!(Number.isInteger(ch.longRunDay)&&(merged?.runDays??[]).includes(ch.longRunDay)))errors.push('longRunDay');
 if(ch.sameTurnConfirmed!==undefined&&typeof ch.sameTurnConfirmed!=='boolean')errors.push('sameTurnConfirmed');
 if(ch.temporaryPreference!==undefined&&ch.temporaryPreference!==null&&!['RUN','STRENGTH','RUN_FIRST','STRENGTH_FIRST'].includes(String(ch.temporaryPreference).toUpperCase()))errors.push('temporaryPreference');
 for(const k of ['from','to'])if(ch[k]!==undefined&&ch[k]!==null&&!isoDay(ch[k]))errors.push(k);
 if(isoDay(ch.from)&&isoDay(ch.to)&&ch.to<ch.from)errors.push('to');
 return errors;
}
const SCHEDULE_KEYS=['runDays','strengthDays','runTurn','strengthTurn','runMinutes','strengthMinutes','longRunDay','longRunMinutes','sameTurnConfirmed','temporaryPreference'];
const mergedSchedule=(s,norm)=>({...clone(s),...Object.fromEntries(SCHEDULE_KEYS.filter(k=>norm[k]!==undefined).map(k=>[k,clone(norm[k])]))});
function normalizedSchedule(schedule){
 schedule.runDays=[...schedule.runDays].sort((a,b)=>a-b);schedule.strengthDays=[...schedule.strengthDays].sort((a,b)=>a-b);
 schedule.sharedDays=schedule.runDays.filter(d=>schedule.strengthDays.includes(d));
 if(schedule.longRunDay!==null&&schedule.longRunDay!==undefined&&!schedule.runDays.includes(schedule.longRunDay))schedule.longRunDay=schedule.runDays.at(-1)??null;
 return schedule;
}
function scheduleChange(ctx){
 const {program,review}=ctx,ch=review.changes;
 if(!ch||typeof ch!=='object'||Array.isArray(ch))return {action:'ASK',reason:'Say which days, shifts or times changed',missingInputs:['changes']};
 const norm={...ch,...(typeof ch.runTurn==='string'?{runTurn:ch.runTurn.toUpperCase()}:{}),...(typeof ch.strengthTurn==='string'?{strengthTurn:ch.strengthTurn.toUpperCase()}:{}),...(typeof ch.temporaryPreference==='string'?{temporaryPreference:ch.temporaryPreference.toUpperCase().replace('_FIRST','')}:{})};
 // The schedule in force where the change starts is the one it changes; the weeks before keep theirs (R7-A.1 C2).
 const start=isoDay(ch.from)?program.weeks.findIndex((x,i)=>i>ctx.w&&x.startDate>=ch.from):ctx.w+1,s=(start>=0&&ctx.sk.at(start)||ctx.sk).c.schedule;
 const schedule=mergedSchedule(s,norm);
 const invalid=scheduleChangeErrors(ch,schedule);
 if(invalid.length)return {action:'ASK',reason:'The new schedule has values the plan cannot use ('+invalid.join(', ')+'); nothing is re-planned until they are corrected',missingInputs:invalid.map(k=>'changes.'+k),counterfactuals:[counter('REARRANGE_FUTURE_WEEKS','REARRANGE_FUTURE_WEEKS',false,'Invalid days, shifts or times would produce sessions the athlete did not choose')]};
 normalizedSchedule(schedule);
 if(!schedule.runDays.length&&program.capability.run.programmed||!schedule.strengthDays.length&&program.capability.strength.programmed)return {action:'ASK',reason:'A programmed sport has no chosen day left; confirm whether to pause it or choose a day',missingInputs:['schedule.days']};
 if(hash(schedule)===hash(s))return {action:'KEEP',reason:'The new schedule matches the current one',counterfactuals:[counter('KEEP','KEEP',true,'No change',{selected:true})]};
 // A change stated for dates (changes.from/to) is never applied beyond them (R7-A). The weekly arrangement cannot hold a dated window of
 // days or shifts, so a bounded change is asked about; an open-ended one starts with the first week that begins on or after its date.
 if(isoDay(ch.to))return {action:'ASK',reason:`The change is stated for ${isoDay(ch.from)&&ch.from!==ch.to?ch.from+' to '+ch.to:ch.to} only; a dated window of days or shifts is not re-planned automatically. Say whether the change is permanent from a date, or move or skip the affected sessions`,missingInputs:['changes.permanentFrom|sessionMove'],counterfactuals:[counter('REARRANGE_FUTURE_WEEKS','REARRANGE_FUTURE_WEEKS',false,'Applying a change stated for some dates to every later week would change days and shifts the athlete did not mention'),counter('ASK','ASK',true,'The scope of the change is the athlete’s statement',{selected:true})]};
 if(start<0)return {action:'KEEP',reason:'The change starts after the last week of this program; the current weeks keep their days and shifts',counterfactuals:[counter('KEEP','KEEP',true,'Nothing in this program falls on or after the stated date',{selected:true})]};
 return rebuild(ctx,{canonical:c=>({...c,schedule:normalizedSchedule(mergedSchedule(c.schedule,norm))}),fromWeek:start,reason:`New chosen days or shifts: same doses rearranged on the new days from ${start===ctx.w+1?'next week':program.weeks[start].startDate}; this week’s remaining sessions are not moved onto days the athlete removed`,action:'REARRANGE_FUTURE_WEEKS'});
}
/**
 * V1CP Blocks 3-4: a change of the athlete's coaching choices (coach profile, volume, difficulty per sport). It is recorded as a decision and
 * re-plans only the weeks after this one, from the current state (rebuild, as a schedule change does): executed sessions and this week's sessions
 * stay as they are, and the profile's review-time levers apply from the next review on. The same choices again change nothing, a value outside
 * the vocabulary is asked, and in the last week the change keeps the weeks (lastWeekKeep).
 */
function preferenceChange(ctx){
 const ch=ctx.review.changes?.coaching;
 if(ch===undefined)return {action:'ASK',reason:'Say which coaching choice changes: the coach profile, the volume or the difficulty',missingInputs:['changes.coaching']};
 const inForce=coachingOf((ctx.sk.at(ctx.w+1)??ctx.sk).c),errors=[],next=mergeCoaching(inForce,ch,errors);
 if(errors.length)return {action:'ASK',reason:'The coaching choices have values the plan cannot use ('+errors.join(', ')+'); nothing changes until they are corrected',missingInputs:errors.map(e=>'changes.'+e)};
 if(hash(next)===hash(inForce))return {action:'KEEP',reason:'These coaching choices are already in force; nothing changes',counterfactuals:[counter('KEEP','KEEP',true,'The same choices again',{selected:true})]};
 const changed=rebuild(ctx,{canonical:c=>({...c,coaching:next}),fromWeek:ctx.w+1,reason:`New coaching choices from next week (${describeCoaching(next)}): the weeks ahead are re-planned from the current state; executed sessions and this week's sessions stay as they are`,action:'PREFERENCE_CHANGE'});
 return changed.proposal?{...changed,disclosures:[...(changed.disclosures??[]),...coachingDisclosures({coaching:next})]}:changed;
}
function unavailableDay(ctx){
 const {program,sk,w,review}=ctx,dates=new Set(Array.isArray(review.changes?.unavailableDates)?review.changes.unavailableDates:[]),week=program.weeks[w];
 const r=unavailableSessions({...ctx,sk:ctx.skw},week.sessions,dates);
 if(!r.hit.length)return {action:'KEEP',reason:'No planned session falls on the unavailable date',counterfactuals:[counter('KEEP','KEEP',true,'Nothing to move',{selected:true})]};
 if(r.race)return {action:'ASK',reason:'The race date is marked unavailable; confirm whether the race still happens on that date or the new date',missingInputs:['event.date'],counterfactuals:[counter('SKIP_RACE','SKIP',false,'Dropping the athlete’s event is their decision, never a scheduling default'),counter('ASK','ASK',true,'The event date is the athlete’s decision',{selected:true})]};
 // The reschedule is an adaptation of this week (R7-A.1 C4): recorded, so a later re-plan of the week applies it again.
 const next=adaptThisWeek(ctx,program,w,r.sessions,adaptation(ctx,'UNAVAILABLE_DAY',{dates:[...dates].filter(d=>typeof d==='string').sort()}));
 const proposal=finishProposal(program,sk,next,{eventId:review.event.id,asOf:ctx.asOf,action:'RESCHEDULE_WITHIN_WEEK',fromWeek:w,throughWeek:w,horizonsConsidered:HORIZONS});
 return {action:'RESCHEDULE_WITHIN_WEEK',reason:'Sessions on the unavailable date are moved within chosen days when that adds no interference, otherwise skipped without debt',proposal,counterfactuals:r.cands.map(({proposalSessions,...c})=>c),horizons:{H0_SESSION:'Unavailable sessions handled',H1_WEEK:'No new day and no stacked work',H2_BLOCK:'Next step gated at the weekly review',H3_GOAL_EVENT:'Unchanged'}};
}
function doubleConflict(ctx){
 const {program,review}=ctx,ch=review.changes??{};
 if(ch.runTurn||ch.strengthTurn||ch.sameTurnConfirmed!==undefined||ch.temporaryPreference)return scheduleChange(ctx);
 const shared=program.weeks.slice(ctx.w).some(week=>week.sessions.some(s=>s.sport==='RUN'&&s.prescription&&week.sessions.some(x=>x.sport==='STRENGTH'&&x.prescription&&x.day===s.day&&(x.turn??null)===(s.turn??null))));
 return {action:'ASK',reason:shared?'Run and strength cannot both fit this shared shift; choose a different shift for one sport or a temporary preference for which goes first':'No planned day puts run and strength in the same shift; say which day or shift conflicts, or a different shift for one sport',missingInputs:['changes.runTurn|changes.strengthTurn|changes.temporaryPreference'],counterfactuals:[counter('OVERLAP','OVERLAP',false,'Overlapping sessions in one window are never valid'),counter('DROP_ONE','DROP',false,'Dropping an essential session needs the athlete’s agency or a dominance proof')]};
}
/**
 * Substitution by movement intent when equipment changes. The change persists: a permanent change becomes the athlete's
 * equipment and templates, a temporary one a dated window, so every later reprojection keeps it. Only strength sessions
 * from today on are re-projected; a new exercise starts with effort-guided establishment and no load is converted.
 */
function equipmentChange(ctx){
 const {program,w,review,asOfLocal,authority}=ctx;
 if(!allows(authority,'R6-SUBSTITUTION'))return {action:'UNSUPPORTED',status:'UNSUPPORTED',reason:'Substitution authority is unavailable'};
 // Window dates are real dates with the end not before the start; anything else is asked, never read as a window (R7-A).
 const ch=review.changes??{},invalid=[];
 for(const k of ['from','to'])if(ch[k]!==undefined&&ch[k]!==null&&!isoDay(ch[k]))invalid.push('changes.'+k);
 if(!invalid.length&&isoDay(ch.from)&&isoDay(ch.to)&&ch.to<ch.from)invalid.push('changes.to');
 if(ch.equipment!==undefined&&ch.equipment!==null&&!(Array.isArray(ch.equipment)&&ch.equipment.every(e=>typeof e==='string')))invalid.push('changes.equipment');
 if(invalid.length)return {action:'ASK',reason:'The equipment change has dates or items the plan cannot use ('+invalid.join(', ')+'); say the equipment and, for a temporary change, its first and last day',missingInputs:invalid,counterfactuals:[counter('SUBSTITUTE','SUBSTITUTE',false,'A window with an unreadable or inverted date would change sessions outside the stated period')]};
 const equipment=[...new Set((ch.equipment??program.canonical.athlete.equipment).map(e=>String(e).toUpperCase()))].sort(),from=ch.from??asOfLocal,to=ch.to??null;
 // A permanent change stated from a later date is an open window from that date: the sessions before it keep their equipment (R7-A.1 C2).
 const permanent=!to&&from<=asOfLocal,knownOnly=!allows(authority,'R6-LOAD-ESTABLISHMENT');
 // A newer statement wins (C5): a permanent change ends every earlier window on the day before it starts.
 const before=list=>list.filter(x=>x.from<from).map(x=>!x.to||x.to>=from?{...x,to:onDate(from,-1)}:x);
 const changed=withContextChange(ctx,program,w,base=>{const canonical=clone(base.canonical);if(permanent){canonical.athlete.equipment=equipment;const kept=before(canonical.equipmentWindows??[]);if(kept.length)canonical.equipmentWindows=kept;else delete canonical.equipmentWindows;}else canonical.equipmentWindows=[...(canonical.equipmentWindows??[]),{from,to,equipment}];const established=Object.keys((ctx.base??program.stateTrace[w])?.strength?.exercises??{});return {...base,canonical,templates:permanent?strengthTemplates(canonical,base.goal,{knownOnly,auth:authority.repertoire,established}):base.templates,...(base.noviceTemplates?{noviceTemplates:permanent?strengthTemplates(canonical,base.goal,{knownOnly,auth:authority.repertoire,established,capped:true}).map(t=>({...t,densityCapped:true})):base.noviceTemplates}:{})};});
 // After a SKILL_MISMATCH the plan never climbs in place of a substitute whose equipment goes: without a lower option it asks (QE-R7B-R2-03).
 const next=changed.program,gap=skillMismatchGap(ctx,next,{accepted:ch.acceptGap===true,input:'changes.acceptGap'});if(gap?.ask)return gap.ask;
 // Only strength is re-planned, from the sessions still ahead (C1, C6), keeping next week's start and this week's adaptations (C3, C4).
 const composed=composeWeeks(ctx,next,{fromWeek:w,sports:['STRENGTH'],evidence:evidenceRule(ctx)});
 if(composed.ask)return askOf(composed);
 const swaps=[],omitted=[];
 for(const wk of program.weeks.slice(w))for(const s of wk.sessions){
   if(s.sport!=='STRENGTH'||!ctx.ahead(s))continue;
   const n=composed.weeks[wk.index].sessions.find(x=>x.id===s.id)??s,before=s.prescription?.exercises??[],after=n.prescription?.exercises??[];
   for(const e of before)if(!after.some(x=>x.id===e.id)){const sub=after.find(x=>x.pattern===e.pattern&&!before.some(y=>y.id===x.id));if(sub)swaps.push({sessionId:s.id,date:s.date,from:e.id,to:sub.id,pattern:e.pattern,requiresEstablishment:sub.load.mode==='ESTABLISH',stimulusChange:sub.load.mode==='BODYWEIGHT'&&e.load.mode!=='BODYWEIGHT'?'Bodyweight practice is a different stimulus, not an equivalent load':null});else omitted.push({sessionId:s.id,date:s.date,exerciseId:e.id,pattern:e.pattern});}
 }
 const inWindow=swaps.filter(x=>x.date>=from&&(!to||x.date<=to));
 // Nothing to substitute now: the statement is still the athlete's equipment on its dates, recorded so a later plan or move keeps it (QE-R7A1-01).
 if(!inWindow.length&&!omitted.length){
  const keep=[counter('KEEP','KEEP',true,'No change needed',{selected:true})];if(hash(next.canonical)===hash(program.canonical))return {action:'KEEP',reason:'Planned exercises already fit the available equipment',counterfactuals:keep};
  const recorded=finishProposal(program,composed.sk,{weeks:composed.weeks,stateTrace:composed.stateTrace,canonical:next.canonical,templates:next.templates,noviceTemplates:next.noviceTemplates??null,contextBefore:next.contextBefore??null},{eventId:review.event.id,asOf:ctx.asOf,action:'KEEP',fromWeek:w,window:{from,to},permanent,swaps:[],omitted:[],horizonsConsidered:HORIZONS});
  return {action:'KEEP',instantiationOnly:true,reason:'Planned exercises already fit the available equipment; the equipment is recorded for the dates stated',proposal:recorded,counterfactuals:keep,disclosures:gap?.disclosure?[gap.disclosure]:[]};
 }
 const substitutions=[...new Map(inWindow.map(x=>[x.from+'>'+x.to,{exerciseId:x.from,selected:x.to,pattern:x.pattern,requiresEstablishment:x.requiresEstablishment,stimulusChange:x.stimulusChange,reason:`Same ${x.pattern.toLowerCase()} intent with available equipment${x.requiresEstablishment?'; the new task starts with effort-guided establishment':''}; no load is converted`}])).values()];
 const proposal=finishProposal(program,composed.sk,{weeks:composed.weeks,stateTrace:composed.stateTrace,canonical:next.canonical,templates:next.templates,noviceTemplates:next.noviceTemplates??null,contextBefore:next.contextBefore??null},{eventId:review.event.id,asOf:ctx.asOf,action:'SUBSTITUTE',fromWeek:w,window:{from,to},permanent,swaps:inWindow,omitted,horizonsConsidered:HORIZONS});
 return {action:'SUBSTITUTE',disclosures:gap?.disclosure?[gap.disclosure]:[],reason:'Equipment changed: same-intent substitutes '+(permanent?'from now on':to?`from ${from} to ${to}`:`from ${from} on`)+'; unfamiliar ones are established by effort; the stimulus change is disclosed',proposal,sk:composed.sk,substitutions,counterfactuals:[counter('KEEP','KEEP',false,'Prescribing unavailable equipment is never valid'),counter('OMIT_STRENGTH','OMIT',false,'Omitting the session loses the strength stimulus when a same-intent substitute exists'),counter('SUBSTITUTE','SUBSTITUTE',true,'Same-intent substitutes that persist through later reviews',{selected:true})],horizons:{H0_SESSION:`${inWindow.length} exercise substitution(s)${omitted.length?`, ${omitted.length} pattern(s) without a substitute disclosed`:''}`,H1_WEEK:'Session count and days unchanged; running unchanged',H2_BLOCK:'No progression on a substitute in its first exposure; originals resume after a temporary window from their last logged load',H3_GOAL_EVENT:'Strength goal continues through same-intent movements'}};
}
function goalChange(ctx){
 const {program,review}=ctx,ch=review.changes&&typeof review.changes==='object'&&!Array.isArray(review.changes)?review.changes:{},c=clone(program.canonical);
 if(ch.goals===undefined&&ch.event===undefined&&ch.eventDate===undefined)return {action:'ASK',reason:ctx.kind==='EVENT_DATE_CHANGE'?'No new event date was supplied; nothing to re-plan':'No new goal was supplied; nothing to re-plan',missingInputs:[ctx.kind==='EVENT_DATE_CHANGE'?'changes.eventDate':'changes.goals']};
 // Goals and events use the intake vocabulary and real dates; anything else is asked, never planned (QRE-R6-11).
 const word=v=>typeof v==='string'?v:v&&typeof v==='object'&&!Array.isArray(v)&&typeof v.kind==='string'?v.kind:null,key=v=>typeof v==='string'?v.trim().toUpperCase().replace(/[\s-]+/g,'_'):null;
 const invalid=[];
 if(ch.goals!==undefined&&(!ch.goals||typeof ch.goals!=='object'))invalid.push('changes.goals');
 if(ch.goals?.run!==undefined&&!RUN_GOALS[key(word(ch.goals.run))])invalid.push('changes.goals.run');
 if(ch.goals?.strength!==undefined&&!STRENGTH_GOALS[key(word(ch.goals.strength))])invalid.push('changes.goals.strength');
 if(ch.event!==undefined&&ch.event!==null&&(typeof ch.event!=='object'||!EVENTS[key(ch.event.kind)]||!isoDay(ch.event.date)))invalid.push('changes.event');
 if(ch.eventDate!==undefined&&!isoDay(ch.eventDate))invalid.push('changes.eventDate');
 if(ch.from!==undefined&&ch.from!==null&&!isoDay(ch.from))invalid.push('changes.from');
 if(ctx.kind==='EVENT_DATE_CHANGE'&&ch.eventDate!==undefined&&!c.goals.event)invalid.push('event');
 if(invalid.length)return {action:'ASK',reason:'The new goal or event is not one the plan can use ('+invalid.join(', ')+'); say the goal and the event date',missingInputs:invalid};
 const run=ch.goals?.run!==undefined?RUN_GOALS[key(word(ch.goals.run))]:c.goals.run.kind,strength=ch.goals?.strength!==undefined?STRENGTH_GOALS[key(word(ch.goals.strength))]:c.goals.strength.kind;
 const event=ch.event===null?null:ch.event?{kind:EVENTS[key(ch.event.kind)],date:ch.event.date,timeGoalMinutes:ch.event.timeGoalMinutes??null}:ctx.kind==='EVENT_DATE_CHANGE'&&ch.eventDate?{...c.goals.event,date:ch.eventDate}:c.goals.event;
 // V1X-EVENTS: a 5K or a marathon enters a plan only through a new plan's intake (where eligibility is read); a plan already made for one keeps
 // it through a date change. Any other change to those distances asks for a new plan.
 // QRE-V1FC-01: a marathon's date is part of its eligibility (the weeks to the race, the block's own projection), read only when a plan is made:
 // a marathon whose date changes asks for a new plan, as a change into one does. The same marathon stated again keeps the plan.
 const sameKind=!!event&&!!c.goals.event&&event.kind===c.goals.event.kind&&allowsEvent(ctx.authority.eventExtension,event.kind)&&(event.kind!=='MARATHON'||event.date===c.goals.event.date);
 if(event&&(!(['10K','HALF_MARATHON'].includes(event.kind)||sameKind)||dayGap(c.startDate,event.date)>=program.weeks.length*7||dayGap(ctx.asOfLocal,event.date)<7))return {action:'ASK',reason:'The new event is outside this program horizon or too close to plan safely; a new program input is needed',missingInputs:['newProgramInput']};
 if(event&&!allows(ctx.authority,'R6-EVENT-TRANSITION'))return {action:'UNSUPPORTED',status:'UNSUPPORTED',reason:'Event transition authority unavailable'};
 const goalKey=g=>hash({run:g.run.kind,strength:g.strength.kind,event:g.event?{kind:g.event.kind,date:g.event.date}:null});
 // The goals a review states, applied to the goals in force: what it does not state keeps each context's own (R7-A.1 C2).
 const stated=g=>{const r=ch.goals?.run!==undefined?run:g.run.kind,st=ch.goals?.strength!==undefined?strength:g.strength.kind,e=ch.event!==undefined?event:ctx.kind==='EVENT_DATE_CHANGE'&&ch.eventDate?(g.event?{...g.event,date:ch.eventDate}:null):g.event;return {run:{kind:e?'RACE':r==='RACE'?'PERFORMANCE':r,raw:r},strength:{kind:st,raw:st},event:e};};
 const before=goalKey(c.goals);
 c.goals=stated(c.goals);
 if(goalKey(c.goals)===before)return {action:'KEEP',reason:'The supplied goal and event match the current ones; nothing to re-plan'};
 const goal=buildGoalModel(c),newPhases=planPhases(c,program.capability,ctx.authority.policy.operational);
 if(event&&newPhases.raceWeek<=ctx.w)return {action:'ASK',reason:'The new date falls inside the current week; confirm the event plan',missingInputs:['event.date']};
 const ahead=ctx.ahead,merged={...newPhases,phases:[...program.phases.phases.slice(0,ctx.w),...newPhases.phases.slice(ctx.w)]},newSk=skeletonOf({...program,canonical:c,goal,phases:merged},ctx.authority);
 // The change reaches this week's remaining days when it moves one of them into or out of the taper, race or post-event window (days count
 // to the race, SSCTR S4: a newer date is the event, R7-A.1 C5), or the race itself is still ahead this week; a goal that only renames a
 // training phase starts next week, as before. Whichever week the re-plan starts from, a return decided this week stays next week's start
 // and this week's adaptations apply again (R7-A.1 C3, C4).
 const eventDay=p=>['TAPER','RACE_WEEK','POST_EVENT'].includes(p),moved=s=>{const now=dayPhaseOf(newSk,ctx.w,s.day),was=dayPhaseOf(ctx.skw,ctx.w,s.day);return now!==was&&(eventDay(now)||eventDay(was));};
 const reachesThisWeek=program.weeks[ctx.w].sessions.some(s=>ahead(s)&&(s.role==='RACE'||moved(s)));
 // A goal stated from a later date starts with the first week that begins on or after it, never earlier (R7-A.1 C2).
 const statedFrom=isoDay(ch.from)?program.weeks.findIndex((x,i)=>i>ctx.w&&x.startDate>=ch.from):ctx.w+1;
 if(statedFrom<0)return {action:'KEEP',reason:'The goal change starts after the last week of this program; the current weeks keep their goals',counterfactuals:[counter('KEEP','KEEP',true,'Nothing in this program falls on or after the stated date',{selected:true})]};
 return rebuild(ctx,{canonical:x=>({...x,goals:stated(x.goals)}),goals:true,fromWeek:reachesThisWeek?ctx.w:statedFrom,reason:'Goal or event date changed: future phases, priorities and arrangements are re-planned from the current state'+(reachesThisWeek?', including this week\u2019s remaining sessions; completed sessions stay as they were':'; completed weeks stay as they were'),action:'REPLAN_FUTURE_PHASES'});
}
// ---------- the interruption a return reports (R7-A.2; R7-A final, audits/domain-coaching-r7a-final-2026-10-28/INTERRUPTION_EPISODE_CONTRACT.md) ----------
/** A recorded return's interruption: its days, its start time when stated, the local day it was reported, its class, the week its re-entry
 * starts and the start it set. A return recorded before R7-A.2 states no dates: its interruption is read as the days that ended the day before
 * its report, and its start as the start of its re-entry week. */
function breakOf(program,d){
 const i=d.interruption??{},day=localDate(d.asOf,program.timezoneOffsetMinutes??0),end=i.endDate??onDate(day,-1);
 return {eventId:d.eventId,episode:i.episode??d.eventId,start:i.startDate??onDate(end,-((i.days??1)-1)),startedAt:i.startedAt??null,end,day,asOf:d.asOf,cls:i.class??null,classBySport:i.classBySport??null,fromWeek:d.fromWeek,supersedes:i.supersedes??null,inputHash:i.inputHash??null,entry:i.entry??program.stateTrace[d.fromWeek]??null,restart:i.restart??null};
}
/**
 * The interruptions the record holds (InterruptionEpisode, Founder 0.1), in the order they were first reported: each is its identity (`id`), its
 * reports in the order they were made, the one in force now (`live`: no newer report of it superseded it) and its first report (`first`), the
 * day its re-entry began.
 */
function episodesOf(program){
 const reports=program.decisions.filter(d=>d.action==='REESTABLISH').map(d=>breakOf(program,d)),gone=new Set(reports.map(b=>b.supersedes).filter(Boolean)),by=new Map();
 for(const b of reports){if(!by.has(b.episode))by.set(b.episode,[]);by.get(b.episode).push(b);}
 return [...by].map(([id,list])=>({id,reports:list,first:list[0],live:list.filter(b=>!gone.has(b.eventId)).at(-1)??list.at(-1)}));
}
/** Training the record shows between two days (exclusive): a session of the plan executed then (Founder 0.3); a conflicted report trains nothing. */
const trainedBetween=(ctx,after,before)=>(ctx.fullLedger??ctx.ledger).some(o=>!o.conflicted&&o.context?.sessionId&&(o.actual?.completed===true||Number(o.actual?.minutes)>0)&&o.localDate>after&&o.localDate<before);
/** An interruption beginning on `start` comes after interruption e's re-entry: after e's days, and on or after e's first report or with training since. */
const afterReentry=(ctx,e,start)=>start>e.live.end&&(start>=e.first.day||trainedBetween(ctx,e.live.end,start));
/**
 * Which interruption a return report is about (R7-A final; Founder 0.2–0.4, §8, §9), in this order:
 * 1. explicit identity: `id` (interruption.episodeId) names a recorded interruption, by its identity or by one of its reports: this is a newer
 *    report of it, which keeps its identity and supersedes its report in force (I1, I3). Only the latest interruption is corrected, and never
 *    back across the re-entry of the one before; a correction of an earlier one is asked. A name the record does not hold is a new interruption
 *    with that identity, under the rule of 3;
 * 2. without one (legacy input, §9), a demonstrable duplicate: the same days as the latest interruption: a newer report of it;
 * 3. a new interruption: it begins after the latest one's re-entry (I2), whatever the dates or the clock of any other report;
 * 4. everything else is asked, never guessed (I9): dates that touch or overlap never make two reports one interruption on their own (0.4).
 */
function interruptionEpisode(ctx,{start,end,id=null}){
 const eps=episodesOf(ctx.program),last=eps.at(-1),prev=eps.at(-2),named=id===null?null:eps.find(e=>e.id===id||e.reports.some(b=>b.eventId===id))??null;
 const dates=['interruption.startDate','interruption.endDate'];
 if(named){
  if(named!==last)return {ask:`This corrects the interruption first reported on ${named.first.day}, but a later interruption (first reported on ${last.first.day}) already set the plan: correct that one, or say the dates as one period`,missingInputs:dates};
  if(prev&&!afterReentry(ctx,prev,start))return {ask:`This correction reaches back across the return reported on ${prev.first.day}: say when the interruption started and ended`,missingInputs:dates};
  return {relation:'SAME_BREAK',episode:named.id,supersedes:named.live.eventId,basis:'EXPLICIT',revision:named.reports.length+1};
 }
 if(last&&id===null&&start===last.live.start&&end===last.live.end)return {relation:'SAME_BREAK',episode:last.id,supersedes:last.live.eventId,basis:'DUPLICATE',revision:last.reports.length+1};
 if(!last||afterReentry(ctx,last,start))return {relation:'NEW',episode:id??ctx.keptEpisode??ctx.declaredBy?.eventId??ctx.review.event.id,supersedes:null,basis:id!==null?'EXPLICIT':!last?'FIRST':start>=last.first.day?'AFTER_REENTRY':'TRAINING_BETWEEN',revision:1};
 if(end<last.live.start||prev&&!afterReentry(ctx,prev,start))return {ask:`This interruption ends before the one reported on ${last.first.day} began, or spans an earlier return: say when it started and ended, as one period`,missingInputs:dates};
 return {ask:`This interruption shares days with the one first reported on ${last.first.day} (${last.live.start} to ${last.live.end}), or follows it with no return or training between, and is not marked as its correction: say whether it corrects that interruption (its episodeId ${last.id}) or is a different one`,missingInputs:['interruption.episodeId']};
}
// ---------- the state model: HistoricalState, PlanningProjection, PlanningView (Founder 2026-10-28; audits/domain-coaching-r7a-state-model-2026-10-28/STATE_MODEL_CONTRACT.md) ----------
// HistoricalState is written in one place, the evidence reducer below, from canonical evidence only. PlanningProjection is the program's
// stateTrace, written only by the planner. PlanningView (planningBase) is the start the planner decides from, a declared combination of the two.
/**
 * The evidence reducer: the evidence state at the start of week k as the record stands at a cut (`at(k)`), the only writer of history. It folds
 * canonical evidence and never reads a value of a stored start (stateTrace):
 * - week 0 is the intake: the athlete's reported current state, as the program recorded it under INTAKE authority (the one start it reads);
 * - a return in force at the cut restarts it from its entry, which the return computed from history, at the return's point (R7-A final §4: the
 *   report in force sets the point of its own week, a late one the point of the break's week); the sessions before that point in its week
 *   belong to the plan before the break (C5);
 * - every other week start applies the week before as evidence, per sport (SSCTR R40): by the weekly review's own rule (weeklyGates on this
 *   state, advanceRun, advanceStrength in evidence mode) on this state's own base, when a review closed that week for the sport before the cut
 *   (WEEK_EVIDENCE) or the athlete executed every row of the sport with every gate ADVANCE or EARNED (COMPLETED_SESSIONS); otherwise by its facts
 *   only (strengthAtBreak in evidence mode; a run keeps its state), so a step needs a closed or complete week (SSCTR S-A; R7-A final P5).
 * The strength state carries the dose each exercise executed (`facts`; EARNED_PROGRESS stays in its ticks, R42). Evidence about one exercise or
 * sport never moves another (I10, I11). From the planning record it reads only the prescription (the week's rows and their summary, `planned`),
 * which decisions closed a week (a start's WEEK_EVIDENCE provenance and its clock) and a return's recorded entry. Memoized per week.
 *
 * Two readings of the same evidence (decision authority closure). HISTORY (the default) is HistoricalState: a week's evidence is judged under
 * the context the athlete executed it in. PLAN is the basis of the PlanningView, the one reading every planning consumer resolves a decision
 * from (QE-R7ASC-04): the same facts, gates and transitions, except that
 * - the transition out of week j follows the context of the week it enters (R7-A.1 C2, as the weekly review, a re-plan and a projection
 *   apply it), so a goal, schedule or event change is applied once, explicitly, at its first week, and never by one consumer only;
 * - the run of a week neither closed nor complete makes no step (every gate HOLD) while the plan's calendar constraints still apply (a trim to
 *   the dose the week prescribed, the next block's resumption, a re-entry dose): an unexecuted week is held, never progressed (QE-R7ASC-02).
 * Neither reading reads a value of PlanningProjection.
 */
function evidenceState(ctx,{cut,day,ledger,program=ctx.program,ret=null,p=null,reading='HISTORY'}){
 const until=Date.parse(cut),seen=ledger.filter(o=>Date.parse(o.observedAt)<until),usable=seen.filter(o=>!o.conflicted),plan=reading==='PLAN';
 const view={...program,decisions:program.decisions.filter(d=>Date.parse(d.asOf)<until)},runKeys=new Set(Object.values(RUN_GATE_ROLE)),memo=new Map();
 // The state after the last week (k = weeks.length, what the public reader reads in that week) falls in no week (state model consumer closure).
 const skOf=j=>ctx.sk.at?.(j)??ctx.sk,inWeek=(k,d)=>!!d&&!!program.weeks[k]&&d>=program.weeks[k].startDate&&d<=onDate(program.weeks[k].startDate,6),before=a=>Date.parse(a.asOf)<until;
 const signals=week=>({systemic:(week.adaptations??[]).some(a=>a.kind==='SYSTEMIC_SIGNAL'&&before(a)),confirmations:Object.assign({},...(week.adaptations??[]).filter(a=>a.kind==='LOAD_CONFIRMATIONS'&&before(a)).map(a=>a.confirmations))});
 // A review closed week j for a sport before the cut: the start of week j+1 (or the start a return of week j+1 replaced) records, for that sport,
 // the weekly review's rule decided before the cut. Its provenance and clock only, never its values.
 const closedBy=(j,sport)=>{const n=program.weeks[j+1];if(!n)return null;const a=(n.startBeforeReturn?n.startBeforeReturnAuthority:n.startAuthority)?.[sport];return a?.provenance===WEEK_START.WEEK_EVIDENCE&&Date.parse(a.evidenceThrough??a.asOf??'')<until?a.evidenceThrough??a.asOf:null;};
 const closed=(j,sport)=>!!closedBy(j,sport);
 // The clock a week's gates are read at: the decision that closed it, else the week's last instant. Their windows (repeated adverse responses,
 // earned surplus, the last regression and return) look back from there, never from the cut, so history does not move with time (P2).
 const tz=program.timezoneOffsetMinutes??0,weekEnd=j=>new Date(Date.parse(onDate(program.weeks[j].startDate,7)+'T00:00:00Z')-tz*60000-1).toISOString();
 const clockOf=j=>[closedBy(j,'STRENGTH'),closedBy(j,'RUN')].filter(Boolean).sort().at(-1)??weekEnd(j);
 // The intake: week 0's start as recorded under INTAKE authority (before any return of week 0 replaced it), without the week's prescription summary.
 const intake=()=>{const w0=program.weeks[0],s=clone(w0?.startBeforeReturn??program.stateTrace[0]);delete s.run.planned;delete s.strength.planned;delete s.strength.entryWeek;delete s.strength.facts;return s;};
 // The return in force at the cut sets the point of the week it was reported in, a late one the point of the break's week (R7-A final §4).
 const returnAt=k=>ret?.entry&&(ret.late?k===p:ret.inForce&&inWeek(k,ret.day))?ret:null;
 const pointOf=k=>{const r=returnAt(k);return r?{kind:'RETURN',week:k,day:r.day,asOf:r.asOf,eventId:r.eventId}:{kind:'WEEK_START',week:k,day:program.weeks[k].startDate,asOf:null,eventId:null};};
 const at=k=>{
  if(memo.has(k))return memo.get(k);
  const r=returnAt(k);let out;
  if(r){const v={basis:WEEK_START.RETURN_ENTRY,week:k};out={state:{run:clone(r.entry.run),strength:clone(r.entry.strength)},values:{RUN:v,STRENGTH:Object.fromEntries(Object.keys(r.entry.strength?.exercises??{}).map(id=>[id,v]))},sport:{RUN:v,STRENGTH:v},since:{day:r.day,asOf:r.asOf},executed:[]};}
  else if(k===0){const v={basis:WEEK_START.INTAKE,week:0},s=intake();out={state:s,values:{RUN:v,STRENGTH:Object.fromEntries(Object.keys(s.strength.exercises).map(id=>[id,v]))},sport:{RUN:v,STRENGTH:v},since:null,executed:[]};}
  else{
   // HISTORY: a week's evidence is judged under the plan the athlete executed that week, its own context (sk.at(j)), never one a later change
   // re-planned, so no later decision (a goal, event or schedule change) rewrites what an earlier week earned (I1, P3). PLAN: the gates and the
   // transition follow the context of the week entered, as the planner's own transitions do (C2; QE-R7ASC-04).
   const j=k-1,P=at(j),week=program.weeks[j],skj=skOf(j),skn=plan?skOf(k):skj,sg=signals(week),clock=clockOf(j);
   // The evidence of the week as read at the cut, from some of its sessions, with the prescription summary that describes them (what the plan
   // prescribed; never the plan's state).
   const read=(sessions,stored,entryWeek)=>{
    const wk={...week,sessions},v={...view,weeks:program.weeks.map((x,i)=>i===j?wk:x)},ev=weekEvidence(v,j,day,seen,ctx.quarantined??[]),used=usedInWeek(wk);
    const vj={...v,decisions:view.decisions.filter(d=>Date.parse(d.asOf)<Date.parse(clock))},systemic=!!ev.systemicConvergence||sg.systemic,{gates}=weeklyGates(vj,skn,j,ev,usable,clock,{systemic,base:P.state});
    return {ev,used,gates,systemic,g:{ALL:'HOLD',...gates},logs:loggedLoads(ev,sg.confirmations),performed:performedInWeek(ev,seen),entryWeek,plannedRun:stored?.run?.planned??plannedOf(wk),plannedStrength:stored?.strength?.planned??plannedStrengthOf(used.map(u=>({...u,sets:u.phasedSets??u.sets})))};
   };
   // The week's sessions after the return whose entry the state before it is (C5), with their own summary: a run planned before the break, inside
   // the pause, is never read as executed (state model consumer closure, Property A; NF-R7ASM-1). The PLAN reading reads a return's own week as the
   // planner's weekly review reads it, every row of the week with the week's summary (E7), whether or not a review closed it: the start it gives
   // is the one that review gives, so a review closing the week never changes the dose (decision authority closure, QE-R7ASC-04).
   const after=P.since?s=>!beforeReturn(program,P.since)(s):()=>true,C5=read(week.sessions.filter(after),P.since?null:program.stateTrace[j]);
   const R=plan&&P.since?read(week.sessions,program.stateTrace[j],program.stateTrace[j]?.strength?.entryWeek):C5;
   // Executed completely: every gate of the sport ADVANCE or EARNED (a gate holds when any row of its role or exercise was not executed as
   // prescribed) and, for strength, every exercise's deciding log usable: a load in an unknown unit is no evidence of any load (Founder §13).
   const complete=sport=>{const {gates,ev,logs}=R,keys=sport==='RUN'?Object.keys(gates).filter(x=>runKeys.has(x)):[...new Set(ev.rows.filter(x=>x.sport==='STRENGTH').flatMap(x=>x.exercises))];return keys.length>0&&keys.every(x=>['ADVANCE','EARNED'].includes(gates[x])&&(sport==='RUN'||!!logs[x]));};
   const how=sport=>closed(j,sport)?WEEK_START.WEEK_EVIDENCE:complete(sport)?'COMPLETED_SESSIONS':null;
   const hr=how('RUN'),hs=how('STRENGTH');
   const run=hr?advanceRun(skn,{...P.state.run,planned:R.plannedRun},j,R.g):plan?advanceRun(skn,{...P.state.run,planned:R.plannedRun},j,{ALL:'HOLD'}):P.state.run;
   const strength=hs?advanceStrength(skn,{...P.state.strength,planned:R.plannedStrength,...(typeof R.entryWeek==='boolean'?{entryWeek:R.entryWeek}:{})},j,R.used,R.g,R.logs,{performed:R.performed,evidenceMode:true}):strengthAtBreak(skj,{...P.state.strength,planned:C5.plannedStrength},C5.used,C5.g,{performed:C5.performed,logged:C5.logs,evidenceMode:true});
   // R7-C G01 (QE-R7B-R2-05): the novice density cap a context starts is a constraint of that context, not evidence, so a week read by its facts
   // only (no review, not complete) starts it exactly as the weekly rule does (advanceStrength, same context and week); only executed evidence
   // releases it, which the facts reading never does.
   if(!hs&&strength.density===undefined&&noviceDensityApplies(skn)&&j<firstStrengthBoundary(skn))strength.density={capped:true};
   const runV=hr?{basis:hr,week:k}:P.values.RUN,sv=hs?{basis:hs,week:k}:null;
   const values=Object.fromEntries(Object.keys(strength.exercises).map(id=>[id,sv??P.values.STRENGTH[id]??{basis:'FACTS',week:null}]));
   // The gates the week was read with (R7-C QE-R7C-07; legacyUnreadWeeks: what the record now shows of the week, against what its review recorded),
   // and, per sport, whether the athlete executed the week completely, whether or not a review closed it (R7-D Phase 3.3: reestablishedBetween).
   // R7-D Phase 3.5 (SSCTR-P34R2-F01): whether the systemic rule held the week's gates (the flag weeklyGates applied to them), for the re-entry
   // predicate, which also reads running through the race touch and race (no gate of their own).
   out={state:{run,strength},values:{RUN:runV,STRENGTH:values},sport:{RUN:runV,STRENGTH:sv??P.sport.STRENGTH},since:null,executed:hs?[]:[...new Set([...P.executed,...Object.keys(C5.performed)])],gates:R.gates,complete:{RUN:complete('RUN'),STRENGTH:complete('STRENGTH')},systemic:R.systemic};
  }
  // V1CP F08 (SSCTR-V1CP returnLadder.loadReference, Q07): a week whose start a Situation 1 return or a readiness restart's hold fixed, by a
  // decision before the cut, starts there for that sport, as the planner placed it: the loads logged on a reduced rung are tolerance evidence
  // only, never the reference, and a held week repeats the start before it.
  if(k>0&&program.weeks[k]&&!returnAt(k))for(const a of program.weeks[k].adaptations??[])if(['WELLBEING_REDUCTION','RETURN_HOLD'].includes(a.kind)&&a.starts&&before(a))for(const [s,rule] of Object.entries(a.starts)){
   const key=s==='RUN'?'run':'strength',st=rule==='FIXED'?(s==='STRENGTH'&&a.fixed?.[s]?withExecutionFacts(a.fixed[s],out.state.strength):clone(a.fixed?.[s]??null)):rule==='REPEAT'?clone(at(k-1).state[key]):null;if(!st)continue;
   const v={basis:WEEK_START.RETURN_ENTRY,week:k};
   out={...out,state:{...out.state,[key]:st},values:{...out.values,[s]:s==='RUN'?v:Object.fromEntries(Object.keys(st.exercises??{}).map(id=>[id,v]))},sport:{...out.sport,[s]:v}};
  }
  memo.set(k,out);return out;
 };
 at.pointOf=pointOf;
 return at;
}
/** The return in force for a decision's own clock: the latest interruption's report in force (every recorded report precedes the decision). */
const returnInForce=program=>{const r=episodesOf(program).at(-1)?.live;return r?.entry?{entry:r.entry,day:r.day,asOf:r.asOf,eventId:r.eventId,late:false,inForce:true}:null;};
/** The evidence state at the decision's own cut, in the PLAN reading every planning consumer resolves from (memoized on the decision's context). */
const decisionEvidence=ctx=>ctx.evidence??=evidenceState(ctx,{cut:ctx.asOf,day:ctx.asOfLocal,ledger:ctx.fullLedger??ctx.ledger,ret:returnInForce(ctx.program),reading:'PLAN'});
/**
 * PlanningView (Founder §1, §15; state model consumer closure §7–§11; decision authority closure): the start of this week the decision plans from,
 * one DecisionContext for every consumer. It is derived and has no historical authority of its own; it declares which structure each part comes
 * from, so no reader confuses it with history:
 * - the evidence, in the PLAN reading of the evidence reducer: the facts and gates of HistoricalState, with each transition under the context of
 *   the week it enters (one goal, phase and schedule per transition, QE-R7ASC-04);
 * - strength: each exercise's dose as one unit, resolved from that reading by resolveExercisePrescription (EarnedProgress: load, repetition
 *   target and tick together, with the dates, return steps, counts and caps only executed evidence moves). An exercise only the plan assumed
 *   established is absent, so its next exposure is an establishment (D52). No projected atom is mixed into a dose (QE-R7ASM-03, F2, F3);
 * - the run: that reading's whole run in every mode (EarnedRunProgress). The projection's targets, ladder steps and unlock counters are never a
 *   start (QE-R7ASM-02, QE-R7ASC-02): two unexecuted weeks advance no threshold, quality, strides, walk/jog step or long run. The modes the
 *   program used (`modeHistory`, SSCTR D47) are a record of the plan, kept from both;
 * - the week's prescription summaries (`planned`) and its entry-week flag from the projection, which describe the rows the week prescribes.
 * The planner reads it; it never writes HistoricalState.
 */
function planningBase(ctx){
 const P=ctx.program.stateTrace[ctx.w],V=decisionEvidence(ctx)(ctx.w).state;
 const run={...clone(V.run),planned:clone(P.run.planned)},modes=[...new Set([...(V.run.modeHistory??[]),...(P.run.modeHistory??[])])].sort();
 if(modes.length)run.modeHistory=modes;else delete run.modeHistory;
 const exercises={};
 for(const [id,h] of Object.entries(V.strength.exercises)){const v=resolveExercisePrescription(h);if(v)exercises[id]=v;}
 // The novice density cap is evidence-gated (B0-C08): a decision reads it from the reducer, never from the projection's assumed release (QE-R7B-03).
 const strength={...clone(P.strength),exercises};if(V.strength.density!==undefined)strength.density=clone(V.strength.density);else delete strength.density;
 return {run,strength};
}
/**
 * Whether this review withdrew or changed evidence the plan may have been built on, and so moved this week's PlanningView (decision authority
 * closure, Property B): it carries a correction or a retraction, or a report that quarantines another in conflict, and the view on the record as
 * the review received it (the carried record, read canonically) differs from the view with the review's reports. New facts alone (a late record
 * of an earlier session) leave a projection ahead of them standing: the plan keeps projecting until a review gates the week.
 */
function viewMovedBy(ctx){
 const obs=(Array.isArray(ctx.review.observations)?ctx.review.observations:[]).filter(o=>o&&typeof o==='object'),start=ctx.program.weeks[ctx.w].startDate,dates=new Map(ctx.program.weeks.flatMap(x=>x.sessions.map(s=>[s.id,s.date])));
 const corrects=obs.some(o=>o.correctionOf!==undefined&&o.correctionOf!==null);
 if(!corrects&&!obs.some(o=>(dates.get(o.sessionId)??start)<start))return false;
 const {ledger,quarantined}=canonicalRecord(ctx.program,Array.isArray(ctx.review.actualLedger)?ctx.review.actualLedger:[],{authority:ctx.authority,cut:ctx.asOf,reads:ctx.reads});
 if(!corrects&&!(ctx.quarantined??[]).some(q=>!quarantined.includes(q)))return false;
 return hash(planningBase({...ctx,fullLedger:ledger,ledger:ledger.filter(o=>!o.conflicted),quarantined,evidence:undefined}))!==hash(ctx.base);
}
/**
 * The canonical factual state before any decision (residual authority closure, QE-R7ADA-01; Founder: raw evidence, dedupe, corrections, retractions
 * and conflicts, the canonical factual state, then the decision). A review under way whose evidence about an earlier week moved this week's
 * PlanningView (viewMovedBy: a correction, a retraction, a newly quarantined conflict) re-plans the sessions still ahead from that view (A3) whatever
 * kind of review carries it; completed sessions keep their rows. A week is under way while any session is still ahead by the one C1 test (a later
 * date, or later today), so a correction on the week's last day re-plans that day's sessions too. The re-plan projects the weeks after this one
 * from the same view and never closes the week: only a review of the complete week applies its evidence. It is a recorded decision
 * (REPLAN_FROM_EVIDENCE) and the handler decides on the program it gives, with the PlanningView read on that program (`ctx`). The same facts
 * therefore give the same factual history whichever review carried them, and no row planned from a retracted fact is the reference a later log is
 * judged against (A1, SSCTR D44). Null when nothing ahead moved; {ask} when the re-plan cannot be composed.
 */
function factualReplan(ctx0){
 if(!(ctx0.ev.pending||ctx0.program.weeks[ctx0.w].sessions.some(s=>s.prescription&&ctx0.ahead(s))))return null;
 // V1CP Fix-Forward NB-4 (SSCTR-V1CPI-04 as ruled): an elapsed ladder week with no check counts as not executed: at any later review, with this
 // week's sessions still ahead, its rung repeats from this week (no debt), before any handler decides (a fact of the record, like the others here).
 let lv=ctx0.program;const lsaid=[];
 if(ctx0.kind!=='RETURN_AFTER_PAUSE'&&ctx0.kind!=='READINESS_DECLARATION')for(const ep of openEpisodes(ctx0)){const miss=missedLadderWeek(ctx0,ep,ctx0.w);if(miss){lv=restartLadder(ctx0,lv,ep,miss,ctx0.w);lsaid.push(missedSaid(ctx0.program,miss,'this week'));}}
 const ladder=lsaid.length?{view:lv,said:lsaid.join('; ')}:null;
 const ctx=ladder?{...ctx0,program:ladder.view}:ctx0;
 // R7-C SSCTR-SD-01: reports that answer the unreported training the run doses ahead depended on re-plan them like a correction (gapAnsweredBy).
 // R7-C QE-R7C-01: so do facts that some earlier decision recorded without applying (a refusal, a clinical route): whenever a run dose still ahead
 // exceeds the single-run ceiling the record allows and no question about the window is open (aboveFactsCeiling), it rests on training the record
 // does not show, whichever review brought the facts.
 const moved=viewMovedBy(ctx),answered=!moved&&gapAnsweredBy(ctx),overCeiling=!moved&&!answered&&!ctx.noCeiling&&!!aboveFactsCeiling(ctx)&&!runGapInForce(ctx);
 // R7-C QE-R7C-07: so do reports already in the record that answer it, whichever decision recorded them (answeredOnRecord): an executed, mixed or
 // adverse answer a refusal (R4) or a clinical route recorded is applied by the next eligible decision, with no re-send.
 const recorded=!moved&&!answered&&!overCeiling&&!ctx.noCeiling&&answeredOnRecord(ctx);
 const origin=moved?'MOVED':answered?'ANSWERED':overCeiling?'CEILING':recorded?'RECORDED':'LADDER';
 if(!moved&&!answered&&!overCeiling&&!recorded&&!ladder)return null;
 // R7-C SSCTR-SD5-01 / QE-R7C-02 (C9): this week's run sessions that elapsed with no report stay unknown in the weeks this re-plan projects.
 const reported=new Set((ctx.fullLedger??ctx.ledger).map(o=>o.sessionId)),uncredited=answered||overCeiling||recorded?ctx.program.weeks[ctx.w].sessions.filter(s=>s.sport==='RUN'&&s.prescription&&s.status!=='SKIPPED'&&!ctx.ahead(s)&&!reported.has(s.id)).map(s=>s.id):[];
 const replan=composeWeeks(ctx,ctx.program,{fromWeek:ctx.w,uncredited});
 if(replan.ask)return {ask:askOf(replan),origin};
 const changed=changedSessions(ctx0.program,replan);if(!changed&&!ladder)return null;
 const proposal=finishProposal(ctx0.program,ctx.sk,replan,{eventId:ctx.review.event.id,asOf:ctx.asOf,action:'REPLAN_FROM_EVIDENCE',fromWeek:ctx.w,horizonsConsidered:HORIZONS});
 const own={...ctx,program:proposal,evidence:undefined};own.base=planningBase(own);
 const other=answered?ANSWERED_REPLAN:overCeiling?CEILING_REPLAN:recorded?RECORDED_REPLAN:null,reason=ladder?[ladder.said,other??(moved?FACTUAL_REPLAN:null)].filter(Boolean).join('; '):other;
 return {proposal,changed,ctx:own,origin,...(reason?{reason}:{}),horizons:horizonSummary(ctx.sk,ctx.program,proposal,{w:ctx.w,changed}),counterfactuals:answered||overCeiling||recorded?[counter('KEEP','KEEP',false,'Keeping the run doses stored while that training had no report would keep the projection, not what the athlete reported'),counter('REPLAN_FROM_EVIDENCE','REPLAN_FROM_EVIDENCE',true,'The sessions still ahead follow the facts the athlete reported',{selected:true,changeCount:changed})]:[counter('KEEP','KEEP',false,'Keeping rows planned from evidence that has since been corrected would judge the next logs against facts that no longer stand'),counter('REPLAN_FROM_EVIDENCE','REPLAN_FROM_EVIDENCE',true,'The sessions still ahead follow the evidence as it now stands',{selected:true,changeCount:changed})]};
}
/**
 * R7-C SSCTR-SD-01: whether this review's own reports answered the unreported training the run doses still ahead depended on. On the record as
 * the review received it (the carried record, read canonically, as viewMovedBy reads it) those doses depend on unreported training
 * (runGapInForce asks); with the review's reports they no longer do: the window is known (sessions reported not done, a known stop; sessions
 * reported done; a run that anchors it). Once the unknown is known, the doses still ahead follow the facts, never the projection stored while it
 * was unknown: this week is re-planned from the facts (factualReplan) before any handler keeps, validates or reduces its doses, so the handler's
 * own signal (a fatigue report, say) applies to the doses the facts give (SSCTR-SD-03). Only reports of sessions dated before this week can answer
 * it (the window is the days before the week). Reports that leave part of the window unknown answer nothing yet: the question stays, about the
 * sessions still unknown (heldByRunGap). A return report declares its own known stop and composes its re-entry from it (returnAfterPause).
 * The re-plan reads the facts as every decision reads them (PlanningView): a past week is closed only by its own review, so a week whose review
 * asked instead of deciding is read from its facts by the evidence reducer (held unless executed completely), never by a review made later.
 */
function gapAnsweredBy(ctx){
 const obs=(Array.isArray(ctx.review.observations)?ctx.review.observations:[]).filter(o=>o&&typeof o==='object'),start=ctx.program.weeks[ctx.w].startDate,dates=new Map(ctx.program.weeks.flatMap(x=>x.sessions.map(s=>[s.id,s.date])));
 if(ctx.kind==='RETURN_AFTER_PAUSE'||!obs.some(o=>(dates.get(o.sessionId)??start)<start)||runGapInForce(ctx))return false;
 const {ledger,quarantined}=canonicalRecord(ctx.program,Array.isArray(ctx.review.actualLedger)?ctx.review.actualLedger:[],{authority:ctx.authority,cut:ctx.asOf,reads:ctx.reads});
 const usable=ledger.filter(o=>!o.conflicted),carried={...ctx,fullLedger:ledger,ledger:usable,quarantined,completedRuns:completedRuns(ctx.program,usable),evidence:undefined};
 carried.base=planningBase(carried);
 return !!runGapInForce(carried);
}
/**
 * R7-C QE-R7C-10 (R7-C Phase 7): the run reports of the weeks before this one that the stored plan did not read, decided per report from the
 * canonical record and the clock of the decision that closed the report's week, never from the gates that decision recorded (a gate is the
 * result of a decision, not proof of which reports it had). By how the week's next start was set (the program's own record):
 * - projected (CONDITIONAL_PLAN: the week's rows were assumed executed): none of the week's run reports was read;
 * - closed by a review (WEEK_EVIDENCE, at its clock `evidenceThrough`): a report the record first held after that clock
 *   (`provenance.firstRecordedAt`) was not read by it; one the record held by then was, whatever it reports (done in full, shortened, adverse or
 *   not done) and whatever gate it gave (HOLD, REGRESS or any other);
 * - any other start (the intake, a return's entry): the week was read.
 * A record written before R7C-FREEZE-4 carries no first-recorded clock: for such a report the R7C-FREEZE-3 reading stands (legacyUnreadWeeks).
 */
function unreadRunReports(ctx){
 const {program,w}=ctx,record=ctx.fullLedger??ctx.ledger,out=new Set();let legacy=null;
 for(const o of record){
  const j=o.context?.weekIndex;if(o.context?.sport!=='RUN'||!Number.isInteger(j)||j<0||j>=w)continue;
  const n=program.weeks[j+1],a=(n.startBeforeReturn?n.startBeforeReturnAuthority:n.startAuthority)?.RUN;
  if(a?.provenance===WEEK_START.CONDITIONAL_PLAN){out.add(o);continue;}
  if(a?.provenance!==WEEK_START.WEEK_EVIDENCE)continue;
  const at=utcTimestamp(o.provenance?.firstRecordedAt);
  if(at?Date.parse(at)>Date.parse(a.evidenceThrough??a.asOf):(legacy??=legacyUnreadWeeks(ctx)).has(j))out.add(o);
 }
 return out;
}
/**
 * The R7C-FREEZE-3 reading (QE-R7C-07), kept only for reports recorded before R7C-FREEZE-4, which carry no first-recorded clock: a week a review
 * closed is unread when every run gate that review recorded holds and the evidence reducer, on the record as it stands, now reads a run of that
 * week as executed (ADVANCE, EARNED or REGRESS). It is sound but incomplete: a run done shorter than prescribed reads HOLD either way (QE-R7C-10).
 */
function legacyUnreadWeeks(ctx){
 const {program,w}=ctx,E=decisionEvidence(ctx),keys=Object.values(RUN_GATE_ROLE),executed=g=>!!g&&keys.some(k=>['ADVANCE','EARNED','REGRESS'].includes(g[k]));
 const decisions=new Map(program.decisions.map(d=>[d.eventId,d])),out=new Set();
 for(let j=0;j<w;j++){
  const n=program.weeks[j+1],a=(n.startBeforeReturn?n.startBeforeReturnAuthority:n.startAuthority)?.RUN,recorded=a?.provenance===WEEK_START.WEEK_EVIDENCE?decisions.get(a.eventId)?.gates:null;
  if(recorded&&!executed(recorded)&&executed(E(j+1).gates))out.add(j);
 }
 return out;
}
/**
 * R7-C QE-R7C-07: whether the record holds reports that answer the unreported training the run doses still ahead depended on, whichever decision
 * recorded them: the state-based form of gapAnsweredBy, which asks the same of the reports one review brings. On the record without the run
 * reports the stored plan did not read (unreadRunReports), those doses depend on unreported training (runGapInForce asks): they were
 * stored while that window was unknown. On the record as it stands they do not: the facts make it known. The answer week is then re-planned from
 * the facts (factualReplan, with C9) before any handler decides, so the same facts give the same plan whether a plain review, a refusal (R4) or a
 * clinical route recorded them, with or without a re-send; a clinical route still decides alone while it stands. Reports that leave part of the
 * window unknown answer nothing yet (runGapInForce asks on the record as it stands). A return report decides its own re-entry.
 */
function answeredOnRecord(ctx){
 if(ctx.kind==='RETURN_AFTER_PAUSE')return false;
 const unread=unreadRunReports(ctx);if(!unread.size)return false;
 const record=ctx.fullLedger??ctx.ledger,read=record.filter(o=>!unread.has(o));
 if(runGapInForce(ctx))return false;
 const usable=read.filter(o=>!o.conflicted),done=completedRuns(ctx.program,usable),start=ctx.program.weeks[ctx.w].startDate,C=ctx.authority.policy.operational.run.singleRunCeiling;
 // A run the stored plan read in the window already makes it known to that plan: nothing was unknown (unknownRunWindow's own first test).
 if(done.some(h=>dayGap(h.date,start)>0&&dayGap(h.date,start)<=C.windowDays))return false;
 const unknown={...ctx,fullLedger:read,ledger:usable,completedRuns:done,evidence:undefined};unknown.base=planningBase(unknown);
 return !!runGapInForce(unknown);
}
const FACTUAL_REPLAN='Evidence about an earlier week changed what this week starts from; the sessions still ahead are planned again from it, completed sessions stay as they were';
const ANSWERED_REPLAN='The reports of the run sessions that had no report answer the question about unreported training: the sessions still ahead are planned from those facts, not from the doses stored while they were unknown; completed sessions stay as they were';
const RECORDED_REPLAN='The run doses still ahead were stored while the record held no report of the run sessions they depended on; the record now holds those reports, whichever decision recorded them: the sessions still ahead are planned from those facts; completed sessions stay as they were';
/** The key (module-private) of a decision made again without the ceiling re-plan or the recorded-answer re-plan, when that decision asks about
 * unknown training (G01). */
const NO_CEILING=Symbol('R7-C: decide without the ceiling or recorded-answer re-plan');
const CEILING_REPLAN='Run doses stored ahead exceed what the recorded runs allow (the longest run completed in the window plus the single-run step, or the reviewed entry when none is), so they rest on training the record does not show: the sessions still ahead are planned from the facts; completed sessions stay as they were';
/**
 * B0-C01 with R7-A A5 (QE-R7B-04): a graduation stands only while its qualifying weeks still qualify on the canonical record, judged as the
 * boundary review judged them (its gates' windows at its clock) with the facts as they now stand. When a correction, a retraction or a quarantine
 * disqualifies one, the same facts known at the boundary would not have graduated: the graduation leaves the contexts from this week (or from
 * its first week, if later), the threshold ladder leaves the sessions ahead, executed sessions stay history, and a later block review can
 * graduate again from new executed weeks. Part of the canonical factual state, before any decision (as factualReplan). Null when it stands.
 */
function graduationWithdrawal(c){
 const grad=c.program.canonical.athlete.runGraduation;
 if(!grad||!Array.isArray(grad.qualifyingWeeks)||!grad.qualifyingWeeks.length)return null;
 const judged={...c,asOf:typeof grad.asOf==='string'?grad.asOf:c.asOf},failed=grad.qualifyingWeeks.map(q=>graduationWeek(judged,q.week)).filter(x=>!x.ok);
 if(!failed.length)return null;
 const from=Math.max(c.w,grad.fromWeek),weeks=failed.map(({week,why})=>({week,why}));
 const reason='A corrected report of week '+weeks.map(x=>x.week).join(' and ')+' no longer meets the graduation evidence: the harder session leaves the plan and easy running continues';
 const entry={...clone(grad),withdrawnFrom:from,withdrawnBy:c.review.event.id,withdrawnAt:c.asOf,failed:weeks,basis:'B0-C01; R7-A A5'};
 const r=rebuild(c,{canonical:x=>{const {runGraduation,...athlete}=x.athlete;return {...x,athlete:{...athlete,runGraduationWithdrawn:[...(x.athlete.runGraduationWithdrawn??[]),entry]}};},fromWeek:c.w,reason,action:'REPLAN_FROM_EVIDENCE'});
 if(!r.proposal)return {ask:r};
 const own={...c,program:r.proposal,evidence:undefined};own.base=planningBase(own);
 return {proposal:r.proposal,changed:changedSessions(c.program,r.proposal),ctx:own,horizons:r.horizons,
  counterfactuals:[counter('KEEP','KEEP',false,'Keeping the harder session would plan it on evidence that no longer stands'),counter('REPLAN_FROM_EVIDENCE','REPLAN_FROM_EVIDENCE',true,reason,{selected:true})],
  disclosures:[{id:'RUN_QUALITY_GRADUATION_WITHDRAWN',blocking:false,informational:true,weeks,fromWeek:from,detail:reason+'; it can be offered again at a later block review from new executed weeks',basis:'B0-C01'}]};
}
/**
 * A decision taken on the factually re-planned program (residual authority closure): a handler's own proposal already carries the re-plan; a decision
 * that changes nothing else proposes the re-plan (REPLAN_FROM_EVIDENCE); a question or a refusal is still asked or refused, with the re-plan proposed,
 * because the facts it follows stand. A clinical route proposes nothing (no dependent prescription).
 */
function withFactualReplan(f,d){
 if(!f||d.status==='CLINICAL_HUMAN_REQUIRED')return d;
 const said=f.reason??FACTUAL_REPLAN,note=said.charAt(0).toLowerCase()+said.slice(1),disclosures=[...(f.disclosures??[]),...(d.disclosures??[])],x=disclosures.length?{disclosures}:{};
 if(d.action==='KEEP')return {...d,...x,action:'REPLAN_FROM_EVIDENCE',instantiationOnly:false,proposal:d.proposal??f.proposal,reason:said+(d.reason?'; '+d.reason:''),horizons:d.proposal?d.horizons:f.horizons,counterfactuals:[...f.counterfactuals,...(d.counterfactuals??[]).filter(c=>c.id!=='KEEP')]};
 if(d.proposal)return {...d,...x,instantiationOnly:false,reason:d.reason+'; '+note};
 return {...d,...x,status:d.status??(d.action==='ASK'?'ASK':undefined),proposal:f.proposal,reason:d.reason+'; meanwhile '+note,horizons:d.horizons??f.horizons};
}
/**
 * HistoricalState (Founder §1, §3, §13): what is known to have happened by a cut, read from canonical evidence only. Public and read-only: it
 * runs the evidence reducer on a program and its completed-work record (`actualLedger`, as evaluateProgram returns it) and reports the state as
 * of the cut: the reducer's own reading of the week the cut falls in, which is that week's facts while it is under way and its closed or complete
 * result once the decision that closes it has been made, so the state is continuous across a week boundary (P2):
 * - per strength exercise, the dose last executed (`lastExecutedLoad` as the evidence settled it, the load and repetitions logged), the last
 *   performed date (`lastPerformedAt`, an execution date only) and EARNED_PROGRESS (`earnedProgress.loadTick`; `stepEarned` when the evidence
 *   released a step the athlete has not executed yet);
 * - the run's evidence-gated state and its capability atoms;
 * - `state`, the same history as a state in the planner's terms (historicalStrength), which is what a return reads (I13).
 */
export function historicalStateOf(program,{asOf,actualLedger=[]},options={}){
 const authority=r6Authority(viewOptions(program,options)),cut=utcTimestamp(asOf);
 if(!validProgram(program)||!authority.policy||!cut)return null;
 const tz=program.timezoneOffsetMinutes??0,day=localDate(cut,tz),sk=skeletonOf(program,authority);
 const k=program.weeks.findIndex(x=>day>=x.startDate&&day<=onDate(x.startDate,6));if(k<0)return null;
 // The record as the runtime reads it (canonicalRecord), never the carried rows as given: a superseded or retracted fact is not evidence here
 // either (Property B, QE-R7ASM-04), so this reader and the decisions' own reducer read one HistoricalState (P7).
 const {ledger,quarantined}=canonicalRecord(program,actualLedger,{authority,cut,reads:options[READS_COMPLETION]});
 const ctx={program,sk,authority,quarantined,fullLedger:ledger,ledger:ledger.filter(o=>!o.conflicted)};
 const E=evidenceState(ctx,{cut,day,ledger,ret:returnInForce({...program,decisions:program.decisions.filter(d=>Date.parse(d.asOf)<Date.parse(cut))})});
 // The reducer's reading of week k itself: facts while the week is under way (nothing closes or completes it yet), its closed or complete result
 // once the decision that closes it has been made. One reading, so the boundary between week k and week k+1 moves nothing (P2).
 const H=E(k+1),strength=H.state.strength,facts=strength.facts??{},resumable=historicalStrength(strength);
 const exercises=Object.fromEntries(Object.entries(resumable.exercises).map(([id,ex])=>{const f=facts[id],earnedStep=!!f&&ex.mode==='KNOWN'&&f.mode==='KNOWN'&&Number.isFinite(strength.exercises[id]?.load)&&strength.exercises[id].load>f.load+1e-9;
  return [id,{mode:ex.mode,lastExecutedLoad:f?.load??null,convention:f?.convention??ex.convention??null,lastExecutedReps:f?.reps??null,liftedLoad:f?.lifted??null,liftedReps:f?.liftedReps??null,lastExecutedOn:f?.on??null,lastPerformedAt:ex.lastPerformed??null,lastExecutedSets:ex.lastExecutedSets??null,earnedProgress:{loadTick:ex.loadTick??0,stepEarned:earnedStep},returnStep:Number.isInteger(ex.returnStep)?ex.returnStep:null}];}));
 const last=program.weeks.length-1,point=E.pointOf(Math.min(last,Math.min(H.sport.RUN.week,H.sport.STRENGTH.week)));
 return freeze({version:HISTORICAL_STATE_VERSION,athleteId:program.athleteId,cut,week:k,point,strength:{exercises},run:{mode:H.state.run.mode,achieved:clone(H.state.run.achieved),longestContinuous:H.state.run.longestContinuous??null},state:{run:clone(H.state.run),strength:resumable},basis:{RUN:H.sport.RUN.basis,STRENGTH:H.sport.STRENGTH.basis}});
}
export const HISTORICAL_STATE_VERSION='R7-HISTORICAL-STATE-1';
/**
 * The canonical record (state model consumer closure, Property B; Founder §6): the completed-work record as evaluateProgram returns it, normalized
 * and bound by the very functions evaluateProgram applies to it (normalizeObservations: duplicates merged, corrections and their supersession,
 * retractions, conflicts quarantined; then bindObservations), at the record's own clock: the latest instant any of its facts became available, or
 * the cut if later. Every fact the record holds is therefore read, a correction made after the cut still replaces what it corrects, and only the
 * reducer's cut (executions observed before it) limits what counts. The superseded rows the record carries stay inert history, as in a decision.
 */
function canonicalRecord(program,actualLedger,{authority,cut,reads=null}){
 const rows=(Array.isArray(actualLedger)?actualLedger:[]).filter(o=>o&&typeof o==='object'&&!isDeclaration(o)),op=authority.policy.operational;
 const latest=rows.reduce((m,o)=>Math.max(m,...[o.correctedAt,o.reportedAt,o.supersededAt,o.observedAt].map(utcTimestamp).filter(Boolean).map(Date.parse)),Date.parse(cut));
 const n=normalizeObservations([],{athleteId:program.athleteId,asOf:new Date(latest).toISOString(),prior:rows,maximumAgeDays:36500,futureSkewSeconds:op.learning.futureClockSkewSeconds,timezoneOffsetMinutes:program.timezoneOffsetMinutes??0,loadIncrements:{...op.strength.smallestIncrement,SINGLE_IMPLEMENT:incrementFor(op.strength,'SINGLE_IMPLEMENT'),MACHINE_STACK:incrementFor(op.strength,'MACHINE_STACK')}});
 const {bound,unbound}=bindObservations(program,n.accepted,op.hybrid,authority.policy,reads);
 return {ledger:[...bound,...unbound],quarantined:n.quarantinedIdentities};
}
/**
 * executedStateAt(start) (R7-A final; Founder 0.5–0.8, §10; SSCTR D59): what the athlete had executed when an interruption began.
 * 1. The point: the start set by the latest decision in force at that moment. The latest interruption before this one, other than this one's own
 *    earlier reports, sets it when one of its reports was made by then (on or before the first day; before the stated start time when there is
 *    one): the report in force then, even if a newer report of it came later (I4). Reported in this week, the start it set from its report on;
 *    reported earlier, the start of this week, which carries it (C5). An interruption first reported only after this one began is still the
 *    latest one before it: the start its report set (0.7; the sessions between its end and its report belong to the plan before it, C5).
 *    Without one, the start of this week.
 *    The start is HistoricalState's (the evidence reducer, state model): never a stored start's values, so the same history gives the same state
 *    whichever side of a week boundary the interruption begins (P5), whichever handler ran meanwhile (I8) and whether the week before was
 *    reviewed (QE-R7AB-01). The record keeps, per value, its basis and the week it comes from.
 * 2. The facts (strengthAtBreak in evidence mode, R7-A.2): the strength exposures the record shows executed after that point and before the
 *    interruption began (planned before it, or executed before it; a conflicted report executes nothing until corrected, QRE-R6-14), each week read
 *    as the weekly review reads it, as facts only (a known load lifted is the load, Founder P5; a load only a row prescribed starts its tick at 0,
 *    R42). Nothing from the start on counts (I7). Runs keep the point's state; what they executed counts through the completed-work record.
 * 3. A session on the first day (0.8): with a stated start time it is before or after it. Without one it cannot be ordered: `state` reads it as
 *    after the start (the first day is a whole day of the interruption, R7-A.2 §5), the other reading is recorded (`point.sameDay`), and
 *    `material` says whether the order changes the state the return starts from (then the return asks).
 * The state returned is history as a return reads it (I13, T13): historicalStrength undoes a step the evidence released but the athlete never
 * executed, so a return starts from the dose last executed; historicalRun does the same for the run (the running state and doses last executed:
 * SSCTR F4, F4-X; QE-R7ADA-02), with the releases the return's class `cls` undoes (none given: every one).
 * `history` is the evidence reducer it read (R7-D Phase 3.3: reestablishedBetween reads the weeks before the start from it).
 */
function stateAtBreak(ctx,{start,startedAt=null,episode=null,cls=null}){
 const {program}=ctx,tz=program.timezoneOffsetMinutes??0,p=Math.max(0,Math.min(ctx.w,Math.floor(dayGap(program.startDate,start)/7)));
 const inForce=b=>startedAt?Date.parse(b.asOf)<Date.parse(startedAt):b.day<=start;
 const E=episodesOf(program).filter(e=>e.id!==episode&&e.live.end<start).reduce((m,e)=>!m||e.live.end>m.live.end||e.live.end===m.live.end&&Date.parse(e.first.asOf)>Date.parse(m.first.asOf)?e:m,null);
 const R=E?E.reports.filter(inForce).at(-1)??E.live:null,late=!!R&&!inForce(R);
 const cut=startedAt??new Date(Date.parse(start+'T00:00:00Z')-tz*60000).toISOString(),all=ctx.fullLedger??ctx.ledger,dayOf=o=>o.localDate??localDate(o.observedAt,tz);
 const weekOf=k=>program.weeks[k],before=a=>Date.parse(a.asOf)<Date.parse(cut);
 // The point: HistoricalState at the interruption's week start, or the return in force there (the evidence reducer).
 const at=evidenceState(ctx,{cut,day:start,ledger:all,ret:R?.entry?{entry:R.entry,day:R.day,asOf:R.asOf,eventId:R.eventId,late,inForce:inForce(R)}:null,p}),H=at(p);
 const after=H.since?s=>!beforeReturn(program,H.since)(s):()=>true;
 const read=sameDay=>{
  const ledger=all.filter(o=>startedAt?Date.parse(o.observedAt)<Date.parse(startedAt):dayOf(o)<start||sameDay&&dayOf(o)===start),executed=new Set(ledger.filter(o=>!o.conflicted).map(o=>o.sessionId));
  const sessions=weekOf(p).sessions.filter(s=>after(s)&&(s.date<start||executed.has(s.id))),skj=ctx.sk.at?.(p)??ctx.sk;
  const v0={...program,weeks:program.weeks.map((x,i)=>i===p?{...x,sessions}:x),decisions:program.decisions.filter(before)};
  const ev=weekEvidence(v0,p,start,ledger,ctx.quarantined??[]),adaptations=weekOf(p).adaptations??[];
  const systemic=!!ev.systemicConvergence||adaptations.some(a=>a.kind==='SYSTEMIC_SIGNAL'&&before(a)),confirmations=Object.assign({},...adaptations.filter(a=>a.kind==='LOAD_CONFIRMATIONS'&&before(a)).map(a=>a.confirmations));
  const logged=loggedLoads(ev,confirmations);
  const {gates}=weeklyGates(v0,skj,p,ev,ledger.filter(o=>!o.conflicted),cut,{systemic,base:H.state}),performed=performedInWeek(ev,ledger);
  return {strength:historicalStrength(strengthAtBreak(skj,H.state.strength,usedInWeek(v0.weeks[p]),{ALL:'HOLD',...gates},{performed,logged,evidenceMode:true})),performed};
 };
 const base=read(false),alt=!startedAt&&all.some(o=>!o.conflicted&&o.context?.sport==='STRENGTH'&&dayOf(o)===start)?read(true).strength:null;
 // The two readings differ materially when they differ in anything but a last performed date (an exercise in use or not, its ceiling, an
 // unlogged load): those set the return's start. A last performed date alone only moves a re-establishment threshold, and the reading kept
 // (the session after the start, so the earlier date) is the conservative one. Judged on the state, never on a plan that later changes.
 const facts=s=>hash({...s,exercises:Object.fromEntries(Object.entries(s.exercises).map(([id,{lastPerformed,...e}])=>[id,e]))});
 const other=alt&&hash(alt)!==hash(base.strength)?hash(alt):null,material=!!other&&facts(alt)!==facts(base.strength);
 // Why the point holds authority as history (Founder §7): per sport, the basis of the evidence it reads, and per value its basis and the week it
 // comes from. The point recorded is the earliest of those weeks (a return's entry when that is the point).
 const point=at.pointOf(Math.min(H.sport.RUN.week,H.sport.STRENGTH.week)),authority={RUN:H.sport.RUN.basis,STRENGTH:H.sport.STRENGTH.basis};
 // The run as a return reads it (decision authority closure, SSCTR F4; residual authority closure, QE-R7ADA-02, F4-X): never above the running
 // state or dose of the runs executed completely since the state's latest entry (the report of the latest return in force, which set the plan from
 // it; else the intake) and before this interruption began (historicalRun): a mode or step the evidence released but the athlete never ran is not
 // tolerated yet. Runs before that report belong to the plan before its break (C5), which the return's entry already read.
 // Which release is undone follows the return's recipe. A short break resumes the last executed doses: every release is undone. A moderate break
 // re-enters a continuous runner from the entry towards the doses executed, and a long one restarts it, so they read the released easy state with
 // its doses capped at the executed ones; an undone return completion or restart switch would resume a return step or restart minutes without the
 // entry. A walk/jog athlete's recipes are the ladder's own (one step back, step 0), so the exit is undone for every break (SSCTR R46).
 const byId=new Map(program.weeks.flatMap(x=>x.sessions.map(s=>[s.id,s]))),since=R?Date.parse(R.asOf):-Infinity;
 const ran=all.filter(o=>!o.conflicted&&!o.partial&&o.context?.sport==='RUN'&&Date.parse(o.observedAt)<Date.parse(cut)&&Date.parse(o.observedAt)>since).sort((a,b)=>Date.parse(a.observedAt)-Date.parse(b.observedAt)).map(o=>{const s=byId.get(o.context.sessionId);return s?.prescription?{role:s.role,dimension:s.progression?.dimension??null,value:s.progression?.value??null,minutes:s.prescription.durationMinutes,week:o.context.weekIndex,tolerated:!['ADVERSE','CONFLICTING'].includes(kindOf(o))}:null;}).filter(Boolean);
 const run=historicalRun(clone(H.state.run),ran,{stateOf:k=>at(k)?.state?.run??null,easyStepMinutes:ctx.sk.op.run.easyStepMinutes,undo:m=>!cls||cls==='SHORT'||m==='WALK_JOG'});
 return {state:{run:run&&(ctx.program.capability?.run?.familiarBouts??[]).length?{...run,familiarBoutsLapsed:true}:run,strength:base.strength},material,point:{...point,authority,values:clone(H.values),executed:[...new Set([...H.executed,...Object.keys(base.performed)])].sort(),...(late?{reportedAfterStart:true}:{}),...(other?{sameDay:other}:{})},history:at};
}
/** The strength start of a return from the state at its interruption: a short one resumes it; a moderate or long one starts the return steps
 * from it, its last executed count the ceiling (SSCTR D49), and its entry week is ahead (returnEntry): an exercise the athlete never executed
 * before the break has no state to start them from, so it enters at the entry dose and follows the return steps like the others, with the normal
 * count as its ceiling and no block credited for weeks it was not executed (strengthEntryWeek, strengthReturnSets; SSCTR-P4-F01). */
const returnStrength=(cls,strength)=>cls==='SHORT'?clone(strength):{...clone(strength),returnEntry:true,exercises:Object.fromEntries(Object.entries(strength.exercises).map(([id,ex])=>[id,startStrengthReturn(clone(ex))]))};
/** The return class an interruption's length gives (the unchanged R6 table, policy operational.return). */
const returnClass=(R,days)=>days<=R.shortMaxDays?'SHORT':days<=R.moderateMaxDays?'MODERATE':'LONG';
/**
 * The entry a return of class `cls` sets from the state at its interruption (R6-NONCLINICAL-RETURN): strength by returnStrength; the run resumed after
 * a short break, re-entered after a moderate one (from the current demonstration's minutes or the reviewed entry dose, the prior tolerated doses its
 * target), restarted after a long one (runs before the break no longer count as reached, so the race statement (SSCTR D47) and the taper, race-week,
 * race-day and next-block doses come only from runs executed after it; author-found with D47). A walk/jog athlete keeps the ladder's own recipe.
 */
function returnEntry(R,cls,prior,demoMinutes=null){
 let runState=clone(prior.run);const strengthState=returnStrength(cls,prior.strength);
 if(cls==='MODERATE'){
  if(runState.mode==='EASY'){const entry=Math.max(R.entryRunMinutes,demoMinutes??R.entryRunMinutes);runState={...runState,mode:'RETURN',returnStep:0,returnFrom:{easy:Math.min(entry,runState.easy??entry),long:runState.long!==null?Math.min(runState.long,entry+5):null},returnTo:{mode:'EASY',easy:runState.easy,long:runState.long,walks:runState.walks,qualityStep:runState.qualityStep,specificStep:runState.specificStep}};}
  else if(runState.mode==='WALK_JOG')runState.walkStep=Math.max(0,runState.walkStep-1);
 }else if(cls==='LONG')runState={...runState,mode:runState.mode==='WALK_JOG'?'WALK_JOG':'RESTART',restart:demoMinutes??R.entryRunMinutes,walkStep:0,longestContinuous:0,achieved:{long:null,easy:null,quality:null,strides:0}};
 return {runState,strengthState};
}
/**
 * Late evidence (R7-A final I6; Founder 0.7): training before the latest interruption that the record now shows, which its return did not read,
 * can change the state that return started from. While that return still sets the plan (until its re-entry week is over), nothing else is
 * planned until the athlete confirms the interruption again (confirmation-first): that newer report reads the whole record. After its re-entry
 * week, the re-entry was executed and reviewed, and a late fact is read as every late fact is read, never by replaying a decision.
 * R7-D Phase 3.4: a return that read an earlier separate break as its own return (OWN_RETURN) is re-read with that same reading, rebuilt from the
 * breaks its record lists (recordedStop), so the earlier break's return is never dropped from the comparison.
 */
function staleReturn(ctx){
 const e=episodesOf(ctx.program).at(-1),r=e?.live;
 // V1CP F08: a readiness restart (DR-148) is never re-read through a return report: its entry read the record per sport at the declaration, and
 // re-reading it would screen its episode's clinical cause again; a late fact is read as every late fact is read.
 if(r?.restart==='READINESS_DECLARED')return null;
 if(!r?.entry?.strength||!r.cls||ctx.w>r.fromWeek)return null;
 const rec=recordedStop(ctx,r.eventId,{start:r.start,end:r.end,days:null,startedAt:r.startedAt},{onlyOwnReturn:true});
 if(rec?.decision)return rec.decision;
 const at=stateForStop(ctx,{start:r.start,startedAt:r.startedAt,episode:e.id},rec?.stop?.own??null);
 // V1CP Fix-Forward cycle (SSCTR-FFR-06): a return that read a sport's own stop (NB-3, classBySport) is compared with the entry of that sport's class.
 if(hash(returnStrength(r.classBySport?.STRENGTH??r.cls,at.state.strength))===hash(r.entry.strength)&&!at.material)return null;
 return {action:'ASK',reason:`Training before the interruption that began on ${r.start} is now recorded, and the return reported on ${r.day} did not read it: confirm that interruption again (episodeId ${e.id}, or the same dates) so its return reads the whole record; nothing else changes until then`,missingInputs:['interruption.episodeId'],question:{episodeId:e.id,startDate:r.start,endDate:r.end,reportedOn:r.day}};
}
/**
 * The facts a return reads from one interruption report: its days, its first and last days (without an end date it ended the day before the
 * review), its start time when stated (it orders a session of its first day, 0.8) and whether it names its interruption (R7-A final §8). Facts
 * out of range or contradicting each other are returned to be asked, never resolved to the least conservative class (QRE-R6-06).
 */
function readBreak(ctx,i){
 const {asOfLocal}=ctx,tz=ctx.program.timezoneOffsetMinutes??0,invalid=[];
 if(i.days!==undefined&&i.days!==null&&!(Number.isInteger(i.days)&&i.days>=1&&i.days<=3650))invalid.push('interruption.days');
 for(const k of ['startDate','endDate'])if(i[k]!==undefined&&i[k]!==null&&!isoDay(i[k]))invalid.push('interruption.'+k);
 const named=i.episodeId!==undefined&&i.episodeId!==null,startedAt=i.startedAt===undefined||i.startedAt===null?null:utcTimestamp(i.startedAt);
 if(named&&!(typeof i.episodeId==='string'&&i.episodeId.trim()!==''&&i.episodeId.length<=200))invalid.push('interruption.episodeId');
 if(i.startedAt!==undefined&&i.startedAt!==null&&!startedAt)invalid.push('interruption.startedAt');
 if(!invalid.length&&startedAt&&isoDay(i.startDate)&&localDate(startedAt,tz)!==i.startDate)invalid.push('interruption.startedAtContradictsStartDate');
 if(!invalid.length&&startedAt&&Date.parse(startedAt)>Date.parse(ctx.asOf))invalid.push('interruption.startedAtAfterThisReview');
 const startDay=isoDay(i.startDate)?i.startDate:startedAt?localDate(startedAt,tz):null;
 if(!invalid.length&&startDay&&isoDay(i.endDate)&&dayGap(startDay,i.endDate)<0)invalid.push('interruption.startAfterEnd');
 if(!invalid.length&&isoDay(i.endDate)&&dayGap(asOfLocal,i.endDate)>0)invalid.push('interruption.endAfterThisReview');
 if(!invalid.length&&startDay&&dayGap(asOfLocal,startDay)>0)invalid.push('interruption.startAfterThisReview');
 if(!invalid.length&&Number.isInteger(i.days)&&startDay&&isoDay(i.endDate)&&Math.abs(i.days-(dayGap(startDay,i.endDate)+1))>1)invalid.push('interruption.daysContradictDates');
 if(invalid.length)return {invalid};
 const end=isoDay(i.endDate)?i.endDate:onDate(asOfLocal,-1),start=startDay;
 return {named,startedAt,start,end,days:Number.isInteger(i.days)?i.days:start?dayGap(start,end)+1:null};
}
/** Planned sessions from one day to another (inclusive) with no report that reads (R7-C G01: unknown is neither done nor not done); a day inside a
 * recorded return's interruption is a known stop. R7-D Phase 3.5 (SSCTR-P34R2-F02): except the episode `except` (the break being read): a newer
 * report of it supersedes the report its recorded return read, so that report's days are no known stop for it (the exception appliedBetween
 * applies), and the sessions a correction uncovers are asked about as a fresh report asks. */
function unreportedBetween(ctx,from,through,except=null){
 if(from>through)return [];
 const reported=new Set((ctx.fullLedger??ctx.ledger).filter(o=>!o.conflicted).map(o=>o.sessionId)),stops=episodesOf(ctx.program).filter(e=>e.id!==except).map(e=>e.live);
 return ctx.program.weeks.flatMap(x=>x.sessions).filter(s=>s.prescription&&s.status!=='SKIPPED'&&s.date>=from&&s.date<=through&&!reported.has(s.id)&&!stops.some(b=>s.date>=b.start&&s.date<=b.end)).sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0);
}
/**
 * R7-D Phase 3.3 and 3.4 (SSCTR-P32-F01, SSCTR-P33-F01, QE-R7D-P33-01): what the training the record shows between two separate breaks re-entered,
 * after the earlier one (`after`, its last day) and before the stop that begins on `before`, per sport. It is read by the evidence reducer's rule by
 * which a week no review closed releases a step (COMPLETED_SESSIONS; SSCTR S-A, E3; R7-A final P5), on the weeks of the plan lying wholly between
 * them (every session a week plans falls after `after` and before `before`, or on `before` itself when the stop states its start time: such a
 * session was executed before the stop began or falls inside it, so the week is complete only if it was executed): a sport re-entered when such a
 * week planning it was executed completely in it, every gate of the sport ADVANCE or EARNED with a usable log for every exercise (so no gated session
 * was missed, partial, unreported or conflicted and none had an adverse response). `full` is the first such week complete in every sport it plans
 * (Phase 3.3's re-entry week); `sport` the first such week per sport. A review that closed a week does not make it one: its gates hold what was not
 * executed as planned. An isolated session, sessions in no such week, a partial, aborted or conflicted report re-enter nothing. No count, length or
 * threshold of its own. The weeks are read on the history the return reading `before` reads (stateAtBreak), without the report a newer report of
 * the break being read (`except`, its episode) supersedes (R7-D Phase 3.5, SSCTR-P34R2-F02).
 */
function reentryBetween(ctx,after,before,startedAt=null,except=null){
 const between=s=>s.date>after&&(s.date<before||!!startedAt&&s.date===before);
 const weeks=ctx.program.weeks.map((x,j)=>({j,startDate:x.startDate,sessions:x.sessions.filter(s=>s.prescription&&s.status!=='SKIPPED')})).filter(x=>x.sessions.length&&x.sessions.every(between));
 if(!weeks.length)return {full:null,sport:{RUN:null,STRENGTH:null}};
 // The re-entry week contract (SSCTR-R7D-P34-DECISION-r1, BR-Q4): running also needs the week's race touch and race, which hold no gate: each
 // finished (an executed report that meets the existing completion rule, never partial: SSCTR-P34R-F02), with no adverse or conflicting response,
 // reported before the stop began. Optional walks, recovery runs, shakeouts and strides never decide a week.
 const tz=ctx.program.timezoneOffsetMinutes??0,cut=Date.parse(startedAt??new Date(Date.parse(before+'T00:00:00Z')-tz*60000).toISOString()),rows=(ctx.fullLedger??ctx.ledger).filter(o=>!o.conflicted&&Date.parse(o.observedAt)<cut);
 const raced=x=>x.sessions.filter(s=>s.sport==='RUN'&&['RACE_TOUCH','RACE'].includes(s.role)).every(s=>rows.some(o=>o.sessionId===s.id&&o.actual?.completed===true&&!o.partial&&!['ADVERSE','CONFLICTING'].includes(kindOf(o))));
 // Running re-enters through a week holding at least one required run (a gated row, the race touch or the race), every one executed as
 // prescribed: its gated rows by the reducer's complete test when it holds any, its race touch and race by their report test (SSCTR-P34R-F03,
 // BR-Q4.4; a race week whose runs are the touch, an optional shakeout and the race). A week whose running is only optional re-enters running
 // nowhere. Only this predicate reads it so: the reducer's step release is unchanged.
 // R7-D Phase 3.5 (SSCTR-P34R2-F01; BR-Q3.2(1), BR-Q4.2, BR-Q6): running never re-enters through a week whose evidence the systemic rule holds (the
 // reducer's flag, the one weeklyGates applies): converging adverse responses hold it whether the week's runs are gated or are the touch and race.
 const gated=x=>x.sessions.some(s=>s.sport==='RUN'&&RUN_GATE_ROLE[s.role]),required=x=>x.sessions.some(s=>s.sport==='RUN'&&(RUN_GATE_ROLE[s.role]||['RACE_TOUCH','RACE'].includes(s.role)));
 const at=stateAtBreak(ctx,{start:before,startedAt,episode:except}).history,done=x=>{const h=at(x.j+1),d=h?.complete;return d?{RUN:required(x)&&(!gated(x)||d.RUN===true)&&raced(x)&&!h.systemic,STRENGTH:d.STRENGTH===true}:null;},plans=x=>[...new Set(x.sessions.map(s=>s.sport))];
 const full=weeks.find(x=>{const d=done(x);return !!d&&plans(x).every(s=>d[s]===true);})??null;
 return {full,sport:Object.fromEntries(['RUN','STRENGTH'].map(S=>[S,weeks.find(x=>{const d=done(x);return !!d&&plans(x).includes(S)&&d[S]===true;})??null]))};
}
/** A return already applied whose interruption lies between two separate breaks: no earlier break is reconstructed across it (QE-R7D-P33-03). Only
 * a return of another episode: the episode of the break being read (`except`), whose earlier report a named correction re-reads, is never one
 * (SSCTR-P34R-F01). */
const appliedBetween=(ctx,after,before,except=null)=>episodesOf(ctx.program).some(e=>e.id!==except&&e.live.end>after&&e.live.start<before);
/**
 * R7-D Phase 3.4 (SSCTR-P33-F01; Founder direction A): the return an earlier separate break `x` would have set had it been applied when the athlete
 * came back, the day after its last day: its own stop (x with the breaks before it, by the same rules), the class that stop's days give and the entry
 * the unchanged R6-NONCLINICAL-RETURN recipe sets from the state at its start, with no current demonstration (the reviewed entry dose). It is a
 * reading of the record, never a decision on it: it adds no row and applies nothing; the return that reads it lists it (separateBreaks, OWN_RETURN).
 */
function ownReturnOf(ctx,x,earlier){
 const R=ctx.sk.op.return,tz=ctx.program.timezoneOffsetMinutes??0,sub=stopOf(ctx,x,earlier);
 if(sub.decision)return sub;
 const cls=returnClass(R,sub.days),st=stateForStop(ctx,{start:sub.start,startedAt:sub.startedAt,episode:x.g.identity,cls},sub.own);
 const {runState,strengthState}=returnEntry(R,cls,st.state,null),day=onDate(x.end,1),asOf=new Date(Date.parse(day+'T00:00:00Z')-tz*60000).toISOString();
 const fromWeek=Math.max(0,Math.min(ctx.program.weeks.length-1,Math.floor(dayGap(ctx.program.startDate,day)/7)));
 return {decision:null,sub,cls,day,material:st.material,read:{action:'REESTABLISH',eventId:x.g.live.eventId,asOf,fromWeek,interruption:{days:sub.days,class:cls,startDate:sub.start,endDate:x.end,...(sub.startedAt?{startedAt:sub.startedAt}:{}),episode:x.g.identity,inputHash:hash(x.g.live.i),entry:{run:clone(runState),strength:clone(strengthState)},ownReturn:true}}};
}
/**
 * The state a return reads at its stop (stateAtBreak). When an earlier separate break is read as its own return (`own`), each sport reads from that
 * return, except a sport the training between re-entered on its own (a whole week of the plan executed completely in it), which reads its executed
 * history as the Phase 3.3 re-entry does: evidence about one sport never moves the other (I10, I11; SSCTR R40, per sport).
 */
function stateForStop(ctx,args,own){
 if(!own)return stateAtBreak(ctx,args);
 const withOwn=stateAtBreak({...ctx,program:{...ctx.program,decisions:[...ctx.program.decisions,own.read]}},args),re=own.reentered;
 if(!re.RUN&&!re.STRENGTH)return withOwn;
 const history=stateAtBreak(ctx,args);
 return {...withOwn,state:{run:re.RUN?history.state.run:withOwn.state.run,strength:re.STRENGTH?history.state.strength:withOwn.state.strength},material:withOwn.material||history.material};
}
/**
 * R7-D Phase 3.5 (QRE2-P34-01): the earlier breaks the latest return read (its separateBreaks rows other than the latest), each with the record's row
 * of the report that return read (its facts matching the hash the return recorded). A newer report of one of them that states its facts again, its
 * start time apart (restates), is that break's report in force for its start time: a re-read of that return reads it (recordedStop), and it is never
 * a break of its own (keptBreaks). So the start-time question a re-read asks (rule 0.8, SSCTR-P34R-F04) is answered by restating that break.
 */
function listedBreaks(program,carried,at){
 const last=episodesOf(program).at(-1),d=last?program.decisions.find(x=>x.action==='REESTABLISH'&&x.eventId===last.live.eventId):null,rows=d?.interruption?.separateBreaks??[];
 if(rows.length<2||!rows.some(b=>b.stop==='LATEST'))return [];
 const decl=new Map(carried.filter(x=>readableDeclaration(program,x,at)).map(x=>[x.eventId,x]));
 return rows.filter(b=>b.stop!=='LATEST').map(b=>({row:b,decl:decl.get(b.eventId)??null})).filter(x=>!!x.decl&&x.decl.inputHash===x.row.inputHash);
}
/** The facts of an interruption report apart from its name and its start time. */
const factsBesideStart=i=>{const {episodeId,startedAt,...x}=i;return hash(x);};
/** Whether report `r` restates listed break `x` (listedBreaks): every fact of it but its name and start time unchanged, and no start time stated or a
 * valid one on that break's first day, no later than the report itself. Any other fact changed is no restatement: it is read as before (a report of
 * an earlier break a return read is asked). */
function restates(program,x,r){
 const i=r.interruption,tz=program.timezoneOffsetMinutes??0;
 if(factsBesideStart(i)!==factsBesideStart(x.decl.interruption))return false;
 if(i.startedAt===undefined||i.startedAt===null)return true;
 const t=utcTimestamp(i.startedAt);return !!t&&localDate(t,tz)===x.row.startDate&&Date.parse(t)<=Date.parse(r.declaredAt);
}
/** The record rows that name listed break `x` (its identity, or the event id of the report the return read), made after the report the return read
 * (an older one is superseded by it), oldest first. */
const naming=(x,rows)=>rows.filter(r=>r.eventId!==x.row.eventId&&Date.parse(r.declaredAt)>Date.parse(x.decl.declaredAt)&&[x.row.episode,x.row.eventId].includes(nameOf(r.interruption))).sort((a,c)=>Date.parse(a.declaredAt)-Date.parse(c.declaredAt));
/** The newest report of listed break `x`, when it restates it: that break's report in force for its start time (a newer report supersedes an older
 * one, I1/I3). Null when there is none, or when the newest changes another fact. */
const restating=(program,x,rows)=>{const n=naming(x,rows).at(-1);return n&&restates(program,x,n)?n:null;};
/** The event ids of the reports of the listed breaks whose newest report restates them: superseded or in force, none is a break of its own. */
function restatedReports(program,rows,at){const ids=new Set();for(const x of listedBreaks(program,rows,at))if(restating(program,x,rows))for(const r of naming(x,rows))ids.add(r.eventId);return ids;}
/** The decision of a return report whose break only restates one the latest return read, when its re-read changes nothing (QRE2-P34-01). */
const restatedKeep=x=>({action:'KEEP',reason:`This report restates the break from ${x.row.startDate} to ${x.row.endDate} (episodeId ${x.row.episode}), which the return in force read: the record keeps it as that break's report, and nothing else changes`,counterfactuals:[counter('KEEP','KEEP',true,'The same break reported again, its start time apart, is no break of its own',{selected:true}),counter('NEW_BREAK','REESTABLISH',false,'Reading it as another break would count the same days twice')]});
/** The listed break whose report in force is this review's own report (its record row: this review's declaration, or the one the record holds for a
 * replay), restating it; else null. */
function restatedBreak(program,carried,asOf,input,declared){
 const at=Date.parse(asOf),readable=carried.filter(r=>readableDeclaration(program,r,at)),row=declared??readable.find(r=>r.eventId===input?.event?.id)??null;
 if(!row)return null;
 const rows=declared?[...readable,declared]:readable;
 return listedBreaks(program,rows,at).find(x=>restating(program,x,rows)?.eventId===row.eventId)??null;
}
/**
 * R7-D Phase 3.4: the stop a recorded return read, rebuilt from its own record (its separateBreaks rows, with each earlier break's declaration still
 * on the carried record), for a later decision that re-reads that return: the late-evidence check (staleReturn; `onlyOwnReturn`: only a return that
 * read an earlier break as its own return needs it) and a newer report of its interruption, which reads the earlier breaks as that return did, with
 * its own facts. Null when the return read no separate break; a decision (ASK) when a declaration it read is no longer on the record.
 */
function recordedStop(ctx,eventId,head,{onlyOwnReturn=false}={}){
 const d=ctx.program.decisions.find(x=>x.action==='REESTABLISH'&&x.eventId===eventId),rows=d?.interruption?.separateBreaks??[],latest=rows.find(b=>b.stop==='LATEST');
 if(!latest||rows.length<2||onlyOwnReturn&&!rows.some(b=>b.stop==='OWN_RETURN'))return null;
 const tz=ctx.program.timezoneOffsetMinutes??0,at=Date.parse(ctx.asOf),decl=new Map((ctx.carried??[]).filter(x=>readableDeclaration(ctx.program,x,at)).map(x=>[x.eventId,x])),list=[];
 for(const b of rows.filter(x=>x!==latest)){
  const x=decl.get(b.eventId);
  if(!x||x.inputHash!==b.inputHash)return {decision:{action:'ASK',reason:`The break from ${b.startDate} to ${b.endDate} (episodeId ${b.episode}), which the return reported on ${localDate(d.asOf,tz)} read with this interruption, is not on the record sent: send the whole record, or report that break again with its episodeId; nothing changes until then`,missingInputs:['actualLedger.interruptionDeclared']}};
  const i=x.interruption,{screen,clinical}=interruptionScreen(i);
  if(clinical)return {decision:clinical};
  // R-F08-1: any report of that episode classed clinical keeps it clinical.
  const reports=[...decl.values()].filter(r=>r.eventId===b.episode||nameOf(r.interruption)===b.episode||r.eventId===b.eventId).sort((a,c)=>Date.parse(a.declaredAt)-Date.parse(c.declaredAt)).map(r=>({eventId:r.eventId,declaredAt:r.declaredAt,i:r.interruption}));
  const cause=reports.find(r=>interruptionScreen(r.i).clinical)??null;
  if(cause)return {decision:episodeClinical({identity:b.episode,clinicalCause:cause,live:reports.at(-1)},tz)};
  if(screen.status==='ASK'){const q=reasonQuestion(screen,i);return {decision:{action:'ASK',reason:`The break from ${b.startDate} to ${b.endDate} (episodeId ${b.episode}): ${q.changed?q.text:'its reason is unclear; say what it was and confirm it involved no pain, injury or illness'}; report it again with its episodeId`,missingInputs:q.missingInputs,screen}};}
  // R7-D Phase 3.5 (QRE2-P34-01): the start time in force is that of the newest report restating this break (restates), else that of the report the
  // return read: the answer to the start-time question a re-read asks is read on every re-read path (late evidence, a correction, a confirmation).
  const newer=restating(ctx.program,{row:b,decl:x},[...decl.values()])??x;
  list.push({g:{identity:b.episode,live:{i,eventId:b.eventId,declaredAt:b.declaredAt},first:{declaredAt:b.declaredAt}},start:b.startDate,end:b.endDate,days:b.days,startedAt:utcTimestamp(newer.interruption.startedAt)});
 }
 // A newer report that states its length and last day but not its first day starts on the day its length gives, as separateStop reads it
 // (QRE-P34-01: an unknown first day is never a date).
 const first=head.start??onDate(head.end,-(head.days-1));
 const H={g:{identity:latest.episode,live:{i:ctx.review?.interruption??{},eventId:ctx.review?.event?.id??latest.eventId,declaredAt:ctx.asOf},first:{declaredAt:latest.declaredAt}},start:first,end:head.end,days:head.days??dayGap(first,head.end)+1,startedAt:head.startedAt};
 const stop=stopOf(ctx,H,list);
 return stop.decision?{decision:stop.decision}:{stop};
}
/**
 * R7-D Phase 3.2 (Founder F02 §3): the stop a return reads when separate breaks are on record and not applied (ctx.separate: each later one named on
 * its own). They stay separate facts with their own identities: no break is joined to another and no duration is added. The stop ends with the
 * latest of them (`head`, the break the return reads) and runs back through each earlier one whose days reach or touch it, or with nothing trained
 * between (every session planned between them reported not done, or none planned): factual continuity. Training between them that is only
 * unreported counts neither as done nor as not done: asked, with its sessions (R7-C G01). Every break is screened and read as the return reads its
 * own. Returns the stop ({start, end, days, startedAt}), the days declared and each break's place in it, or the decision to return.
 * R7-D Phase 3.3 (SSCTR-P32-F01; Founder direction B): known training between them ends the stop only when it re-entered the athlete
 * (reentryBetween: a whole week of the plan executed completely). Then the earlier break is history (TRAINING_AFTER, with the week it was
 * re-entered in) and the training after it a fact the state reads (the existing return rules). Training short of that (an isolated session, any
 * sessions in no complete week, a partial or aborted one) is a fact of the stop, not a re-entry: the stop runs back through the earlier break as
 * with nothing trained between (TRAINING_NOT_REESTABLISHED), so a later break never erases an earlier one's effect.
 * R7-D Phase 3.4 (SSCTR-P33-F01; Founder direction A): when the training between completed a whole week of the plan in one sport but not in every
 * sport it plans, those weeks are training, never stop days: the earlier break is read as its own return, as if applied when the athlete came back
 * (OWN_RETURN, ownReturnOf), the training after it is read by the evidence reducer from that return, and the later break is classed by its own days.
 * A sport that has its own whole complete week reads its executed history (stateForStop). Isolated, partial or aborted training in no such week, or
 * none, still leaves the stop running through the earlier break.
 */
function separateStop(ctx,head){
 const tz=ctx.program.timezoneOffsetMinutes??0,day=g=>localDate(g.first.declaredAt,tz),headG=ctx.separate.find(g=>g.identity===ctx.keptEpisode),list=[];
 for(const g of ctx.separate.filter(x=>x!==headG)){
  const i=g.live.i,who=`The break reported on ${day(g)} (episodeId ${g.identity})`,{screen,clinical}=interruptionScreen(i);
  if(clinical)return {decision:clinical};
  if(g.clinicalCause)return {decision:episodeClinical(g,tz)};
  if(screen.status==='ASK'){const q=reasonQuestion(screen,i);return {decision:{action:'ASK',reason:`${who}: ${screen.basis==='MISSING_REASON'?'say what interrupted training (for example travel, work, family, illness or injury)':q.changed?q.text:'its reason is unclear; say what it was and confirm it involved no pain, injury or illness'}; report it again with its episodeId`,missingInputs:q.missingInputs,screen}};}
  const f=readBreak(ctx,i);
  if(f.invalid)return {decision:{action:'ASK',reason:`${who}: its facts are out of range or contradict each other (${f.invalid.join(', ')}); report it again with its episodeId and when it started and ended`,missingInputs:f.invalid}};
  if(f.days===null)return {decision:{action:'ASK',reason:`${who} has no length: report it again with its episodeId and its start and end dates`,missingInputs:['interruption.days']}};
  list.push({g,start:f.start??onDate(f.end,-(f.days-1)),end:f.end,days:f.days,startedAt:f.startedAt});
 }
 const H={g:headG,start:head.start??onDate(head.end,-(head.days-1)),end:head.end,days:head.days,startedAt:head.startedAt};
 return stopOf(ctx,H,list);
}
/**
 * The stop that ends with break H, read back through the earlier separate breaks in `list` (latest-ending first), each placed: OVERLAPS or TOUCHES
 * (its days reach the stop), TRAINING_AFTER (a whole week executed completely in every sport after it: history, with reentryWeek), OWN_RETURN (a whole
 * week executed completely in one sport only: it is read as its own return, R7-D Phase 3.4), TRAINING_NOT_REESTABLISHED or NO_TRAINING_BETWEEN (the
 * stop runs through it). Breaks before a TRAINING_AFTER one are history too; breaks before an OWN_RETURN one belong to that return's own stop
 * (WITHIN_OWN_RETURN). Unreported sessions between are asked before a break is placed by what was trained (TRAINING_BETWEEN_BREAKS).
 */
function stopOf(ctx,H,list){
 const tz=ctx.program.timezoneOffsetMinutes??0,day=g=>localDate(g.first.declaredAt,tz),place=new Map([[H.g,'LATEST']]);
 let start=H.start,startedAt=H.startedAt,at=H,reentry=null,own=null;
 const sorted=[...list].sort((a,b)=>a.end<b.end?1:a.end>b.end?-1:a.start<b.start?1:a.start>b.start?-1:0);
 // V1CP A3 (SSCTR-V1CP Q02, option A; SSCTR-P5H-O02, holdout shape R7D-H28): per sport, a sport with no live session planned on any day strictly
 // between two separate breaks runs its own stop back through the earlier break (the existing continuity rule, 'none planned', read per sport);
 // its return class is the existing class of its own stop days, and the other sport keeps today's reading. It only lengthens a sport's stop.
 const plannedBetween=(S,after,before)=>ctx.program.weeks.some(w=>w.sessions.some(x=>x.sport===S&&x.prescription&&x.status!=='SKIPPED'&&x.date>after&&x.date<before));
 const ownStart={};for(const S of ['RUN','STRENGTH']){let st=H.start;for(const x of sorted){if(x.end>=onDate(st,-1)||!plannedBetween(S,x.end,st)){if(x.start<st)st=x.start;}else break;}
  // V1CP F08 (SSCTR-V1CPI-03, I-15): the window's rest, light-activity and waiting days right before it count as days without the sport.
  ownStart[S]=f08RestBefore(ctx,S,st);}
 for(let k=0;k<sorted.length;k++){
  const x=sorted[k];
  if(x.end>=onDate(start,-1)){place.set(x.g,x.end>=start?'OVERLAPS':'TOUCHES');if(x.start<start){start=x.start;startedAt=x.startedAt;at=x;}else if(x.start===start&&x.startedAt&&(!startedAt||Date.parse(x.startedAt)<Date.parse(startedAt)))startedAt=x.startedAt;continue;}
  const by=reentryBetween(ctx,x.end,start,startedAt,H.g.identity);
  if(by.full){reentry=by.full;break;}
  const from=onDate(x.end,1),through=onDate(start,-1),unknown=unreportedBetween(ctx,from,through,H.g.identity),n=unknown.length;
  if(n)return {decision:{action:'ASK',reason:`The breaks reported on ${day(x.g)} (${x.start} to ${x.end}) and on ${day(at.g)} (${at.start} to ${at.end}) are separate, and ${n} planned session${n>1?'s':''} between them (${from} to ${through}) ha${n>1?'ve':'s'} no report: say what was done (report the sessions, done or not done); training that is only unreported counts neither as done nor as not done, and the return depends on it`,missingInputs:['observations.unreportedSessions'],question:{kind:'TRAINING_BETWEEN_BREAKS',unreported:{from,through,sessionIds:unknown.map(s=>s.id)},breaks:[{episodeId:x.g.identity,startDate:x.start,endDate:x.end},{episodeId:at.g.identity,startDate:at.start,endDate:at.end}]}}};
  if((by.sport.RUN||by.sport.STRENGTH)&&!appliedBetween(ctx,x.end,start,H.g.identity)){
   const r=ownReturnOf(ctx,x,sorted.slice(k+1).filter(y=>!place.has(y.g)));
   if(r.decision)return {decision:r.decision};
   // SSCTR-P34R-F04 (BR-Q1.3, rule 0.8): strength read from that own return (not re-entered between) starts from the state at its stop, which a
   // strength session on that stop's first day with no stated start time can change: asked, as a single-break return asks, never guessed.
   if(r.material&&!by.sport.STRENGTH){const b=r.sub.startBreak;return {decision:{action:'ASK',reason:`A strength session was recorded on ${r.sub.start}, the day the break reported on ${day(b.g)} (episodeId ${b.g.identity}) began, and whether it came before that break changes the state its own return starts from: report that break again with its episodeId and the time it began (interruption.startedAt)`,missingInputs:['interruption.startedAt'],question:{episodeId:b.g.identity,startDate:r.sub.start}}};}
   own={episode:x.g.identity,read:r.read,cls:r.cls,days:r.sub.days,startDate:r.sub.start,endDate:x.end,returnDay:r.day,reentered:{RUN:by.sport.RUN?.startDate??null,STRENGTH:by.sport.STRENGTH?.startDate??null},within:new Map(r.sub.record.map(b=>[b.episode,b.stop]))};
   place.set(x.g,'OWN_RETURN');break;
  }
  place.set(x.g,trainedBetween(ctx,x.end,start)?'TRAINING_NOT_REESTABLISHED':'NO_TRAINING_BETWEEN');start=x.start;startedAt=x.startedAt;at=x;
 }
 const all=[H,...list].sort((a,b)=>a.start<b.start?-1:a.start>b.start?1:0),placed=x=>place.has(x.g),ownRow=x=>place.get(x.g)==='OWN_RETURN';
 const bySport=Object.fromEntries(['RUN','STRENGTH'].filter(S=>ownStart[S]<start).map(S=>[S,{start:ownStart[S],days:dayGap(ownStart[S],H.end)+1}]));
 return {start,end:H.end,days:start===H.start?H.days:dayGap(start,H.end)+1,startedAt,startBreak:at,continuous:start!==H.start,own,...(Object.keys(bySport).length?{bySport}:{}),
  declared:[{start,end:H.end},...list.filter(x=>!placed(x)||ownRow(x)).map(x=>({start:x.start,end:x.end}))],
  record:all.map(x=>({episode:x.g.identity,eventId:x.g.live.eventId,declaredAt:x.g.live.declaredAt,inputHash:hash(x.g.live.i),startDate:x.start,endDate:x.end,days:x.days,
   stop:place.get(x.g)??(own?'WITHIN_OWN_RETURN':'TRAINING_AFTER'),
   ...(!placed(x)&&reentry?{reentryWeek:reentry.startDate}:{}),
   ...(ownRow(x)?{ownReturn:{class:own.cls,days:own.days,startDate:own.startDate,endDate:own.endDate,returnDay:own.returnDay,reentered:own.reentered}}:{}),
   ...(!placed(x)&&own?{ownReturnOf:own.episode,stopInOwnReturn:own.within.get(x.g.identity)??null}:{})}))};
}
/**
 * V1CP F08 (SSCTR-V1CPI-03, I-15 as modified): a Situation 1 window's rest and light-activity days and the days waiting for its check, right before
 * day `st`, are days without sport S planned. Returns the earliest such day (else `st`). A region-limited strength window keeps the other rows, so
 * it is no day without strength.
 */
function f08RestBefore(ctx,S,st){
 // A marker acts inside its own week only: an open wait ends with its week.
 const on=(d,ok)=>ctx.program.weeks.some(w=>d>=w.startDate&&d<=onDate(w.startDate,6)&&(w.adaptations??[]).some(a=>a.kind==='WELLBEING_REDUCTION'&&ok(a)&&a.rungs?.[S]&&a.startDate<=d&&(!a.endDate||a.endDate>=d)));
 const rest=a=>['WINDOW','WAIT'].includes(a.phase)&&['R0','R1','WAIT'].includes(a.rungs[S])&&(S!=='STRENGTH'||!a.region);
 // V1 Coaching Integration Boundary SSCTR-FFC-02 (I-15 and NB-3 with SSCTR-FF-N1: days without training are days without training, whether rest,
 // waited or an unexecuted return week; C-Q05-5): a day of a Situation 1 return ladder or REDUCE window of S with no executed session of S counts too.
 // An executed session stops the scan (the sport trained then), as the return stretch rule of sportPlan (SSCTR-FFR-02).
 const held=a=>a.phase==='LADDER'||a.phase==='WINDOW'&&['R2','R3'].includes(a.rungs[S]);
 const did=d=>executionOf(ctx,sessionsIn(ctx.program,[S],d,d)).done;
 for(let guard=0;guard<60;guard++){const prev=onDate(st,-1);if(!on(prev,rest)&&!(on(prev,held)&&!did(prev)))break;st=prev;}
 return st;
}
/** Nonclinical return: current evidence is the start, prior tolerated dose the ceiling; no universal percentage rollback. */
function returnAfterPause(ctx){
 const {program,sk,w,review,asOfLocal}=ctx,i=interruptionOf(review),R=sk.op.return,tz=program.timezoneOffsetMinutes??0;
 // The same report again (one event id, the same facts) is already recorded: nothing changes and no interruption is added (R7-A final P6).
 // One event id carrying other facts is asked, never applied. A return that read separate breaks records each one's facts (R7-D Phase 3.2).
 const again=program.decisions.find(d=>d.action==='REESTABLISH'&&d.eventId===review.event.id);
 if(again)return (again.interruption?.inputHash??hash(i))===hash(i)||(again.interruption?.separateBreaks??[]).some(b=>b.inputHash===hash(i))?{action:'KEEP',reason:'This interruption report is already recorded; nothing changes',counterfactuals:[counter('KEEP','KEEP',true,'A report recorded once is never applied twice',{selected:true})]}:{action:'ASK',reason:'This report id already belongs to a different interruption report; send a correction as a new report of that interruption (its episodeId)',missingInputs:['event.id']};
 const {screen,clinical}=interruptionScreen(i);
 if(clinical)return clinical;
 if(!allows(ctx.authority,'R6-NONCLINICAL-RETURN'))return {action:'UNSUPPORTED',status:'UNSUPPORTED',reason:'Nonclinical return authority unavailable'};
 // V1CP A1 (QRE-P5H-F01): the question names only what is missing, so answering it is its exit (reasonQuestion).
 if(screen.status==='ASK'){const q=reasonQuestion(screen,i);return {action:'ASK',reason:screen.basis==='MISSING_REASON'?'Say what interrupted training (for example travel, work, family, illness or injury) before a nonclinical restart':q.changed?`Before a nonclinical restart, ${q.text}${screen.matched?.length?' (the reason mentions: '+screen.matched.join(', ')+')':''}`:'The interruption reason is unclear; say what it was and confirm it involved no pain, injury or illness',missingInputs:q.missingInputs,screen};}
 // Interruption facts out of range or contradicting each other are asked, never resolved to the least conservative class (QRE-R6-06).
 const f=readBreak(ctx,i);
 if(f.invalid)return {action:'ASK',reason:'The interruption facts are out of range or contradict each other ('+f.invalid.join(', ')+'); say when it started and when it ended',missingInputs:f.invalid,screen};
 // Without an end date the interruption ended the day before this return review.
 const {named}=f;let {startedAt,start,end,days}=f;
 if(days===null)return {action:'ASK',reason:'The interruption length decides the re-entry stage; supply start and end dates',missingInputs:['interruption.days']};
 // R7-D Phase 3.2: separate breaks on record and not applied are read together: the stop this return reads (separateStop).
 // R7-D Phase 3.4: a newer report of the latest interruption, whose return read separate breaks, reads them again as that return did, with its own
 // facts (recordedStop): a correction of the latest break never drops an earlier one (the direction of SSCTR-P32-F01, through a correction).
 let sep=null;
 if(ctx.separate){sep=separateStop(ctx,{start,end,days,startedAt});if(sep.decision)return sep.decision;}
 // R7-D Phase 3.5 bounded cycle (QRE-P35-01): so does an unnamed report with the latest interruption's days (R7-A §9's demonstrable duplicate,
 // which the I6 question offers: "or the same dates"): it re-reads that return as the named report does. A return that read no separate break is
 // unchanged (recordedStop gives null).
 else{const last=episodesOf(program).at(-1),dup=!named&&!!last&&(start??onDate(end,-(days-1)))===last.live.start&&end===last.live.end,r=last&&(named?(last.id===i.episodeId||last.reports.some(b=>b.eventId===i.episodeId)):dup)?recordedStop(ctx,last.live.eventId,{start,end,days,startedAt}):null;if(r?.decision)return r.decision;sep=r?.stop?{...r.stop,reread:true}:null;}
 if(sep)({start,end,days,startedAt}=sep);
 const assessedDay=dayOf(review.eligibility?.assessedAt);
 if(!assessedDay||dayGap(end,assessedDay)<0)return {action:'ASK',reason:'Eligibility must be assessed on or after the interruption ended',missingInputs:['eligibility.assessedOnOrAfterInterruptionEnd']};
 const pauseStart=start??onDate(end,-(days-1)),demo=review.currentDemonstration,demoDay=String(demo?.observedAt??'').slice(0,10);
 // A current demonstration is a completed conversational easy run with compatible response and function, observed after the interruption began.
 // A demonstration shorter than the minimum easy session demonstrates no easy-run capacity (QRE-R6-06: out-of-range return facts).
 const demoOk=!!demo&&(demo.sport??demo.modality??demo.prescription?.modality)==='RUN'&&R.demonstration.families.includes(demo.family??demo.prescription?.family)&&demo.completed===true&&(demo.minutes??demo.prescription?.durationMinutes)>=sk.op.run.minimumSessionMinutes&&(['CONVERSATIONAL','EASY','ON_TARGET'].includes(String(demo.effort??'').toUpperCase())||demo.prescription?.effortDomain==='EASY_CONVERSATIONAL')&&demo.response==='COMPATIBLE'&&demo.ordinaryFunction==='COMPATIBLE'&&demo.nextDayFunction==='NORMAL'&&isoDay(demoDay)&&dayGap(pauseStart,demoDay)>=0&&dayGap(demoDay,asOfLocal)>=0&&dayGap(demoDay,asOfLocal)<=R.currentDemonstrationMaxAgeDays;
 const cls=returnClass(R,days);
 // V1CP A3: a sport whose own stop is longer (stopOf bySport) takes its own class; the other keeps the stop's class.
 // V1CP Fix-Forward NB-3 (SSCTR-V1CPI-03, QRE-V1CPR-01; I-15 as modified): a single declared break reads, per sport, the Situation 1 window's rest and
 // waiting days right before it as days without that sport (f08RestBefore), as the separate-breaks path does; it only lengthens a sport's stop.
 const ownBySport=sep?sep.bySport??null:(()=>{const s0=start??onDate(end,-(days-1)),o=Object.fromEntries(['RUN','STRENGTH'].map(S=>[S,f08RestBefore(ctx,S,s0)]).filter(([,st])=>st<s0).map(([S,st])=>[S,{start:st,days:dayGap(st,end)+1,basis:'F08_REST_BEFORE'}]));return Object.keys(o).length?o:null;})();
 const clsRun=ownBySport?.RUN?returnClass(R,ownBySport.RUN.days):cls,clsStrength=ownBySport?.STRENGTH?returnClass(R,ownBySport.STRENGTH.days):cls;
 // Which interruption this report is about and what the athlete had executed when it began (R7-A final): a newer report of the same
 // interruption keeps its identity, supersedes its report in force and starts from what preceded it, whichever week it comes in (I1, I3, 0.6);
 // a new interruption starts from what the athlete had then, after the earlier one's re-entry, with the exposures executed before it (I2, I4).
 const ep=interruptionEpisode(ctx,{start:pauseStart,end,id:named?i.episodeId:null});
 if(ep.ask)return {action:'ASK',reason:ep.ask,missingInputs:ep.missingInputs,screen};
 // A new interruption starts from the latest one's return, so that return must have read the training before it (I6, confirmation-first).
 const stale=ep.relation==='NEW'?staleReturn(ctx):null;
 if(stale)return {...stale,screen};
 // R7-D Phase 3.4: with an earlier separate break read as its own return, the state comes from that return (stateForStop).
 const at=stateForStop(ctx,{start:pauseStart,startedAt,episode:ep.episode,cls},sep?.own??null);
 // A strength session on the first day without a stated start time, whose order changes the state the return starts from: asked (0.8).
 if(at.material)return {action:'ASK',reason:`A strength session was recorded on ${pauseStart}, the day the interruption began, and whether it came before the interruption changes the state the return starts from: say the time the interruption began (interruption.startedAt)`,missingInputs:['interruption.startedAt'],screen};
 const prior=at.state;
 // Strength: a short interruption resumes the last completed doses (the next step waits for observed execution); a moderate or long one
 // starts the return steps (returnStrength). The run: returnEntry.
 const demoMinutes=demoOk&&Number.isFinite(demo.minutes??demo.prescription?.durationMinutes)?Math.min(demo.minutes??demo.prescription.durationMinutes,prior.run.easy??R.entryRunMinutes*2):null;
 const eRun=returnEntry(R,clsRun,prior,demoMinutes),{runState}=eRun,{strengthState}=clsStrength===clsRun?eRun:returnEntry(R,clsStrength,prior,demoMinutes);
 const returnRuns=[...ctx.completedRuns,...(demoMinutes?[{date:demoDay,minutes:demo.minutes??demoMinutes,source:'CURRENT_DEMONSTRATION'}]:[])];
 const ahead=ctx.ahead,futureThisWeek=program.weeks[w].sessions.filter(s=>s.prescription&&ahead(s)).length,fromWeek=futureThisWeek>=2||w+1>=program.weeks.length?w:w+1;
 // A newer report of the same break replaces the adaptations its earlier report recorded on these weeks (R7-A.1 C5); a separate break's
 // stay with that break (R7-A.2 I9). This report records its own, with its break (C4): the wait of the sessions still ahead when re-entry
 // starts next week, and, after a short break, the easy first quality slot still ahead (SSCTR R27).
 const fact=kind=>adaptation(ctx,kind,{episode:ep.episode,past:program.weeks[w].sessions.filter(s=>s.date===asOfLocal&&!ahead(s)).map(s=>s.id)});
 const strip=x=>{const list=(x.adaptations??[]).filter(a=>!(['RETURN_WAIT','SHORT_RETURN_EASY'].includes(a.kind)&&(a.episode??a.eventId)===ep.episode)),y={...x};if(list.length)y.adaptations=list;else delete y.adaptations;return y;};
 // V1CP F08: a declared break's return supersedes a Situation 1 episode and a readiness restart's holds from this week (C-Q05-6: never converted).
 let base=endF08Marks({...program,weeks:program.weeks.map((x,k)=>k>=w?strip(x):x)},w,asOfLocal,review.event.id);
 if(fromWeek===w+1){const a=fact('RETURN_WAIT');base={...base,...adaptThisWeek(ctx,base,w,waitSessions({...ctx,sk:ctx.skw},base.weeks[w].sessions,a),a)};}
 // After a short break the first quality slot still ahead of this report runs easy (SSCTR R27, D58): recorded on the week re-entry starts,
 // the composition moves it on to the first week that holds such a slot, so later re-plans and the weekly review keep exactly one. A newer
 // report of the same break whose slot is already history keeps that slot: nothing else changes (R7-A.2 I2, I9).
 const slotRun=ep.relation==='SAME_BREAK'&&program.weeks.some(x=>x.sessions.some(s=>s.easedFor===ep.episode&&!ahead(s)));
 if(clsRun==='SHORT'&&!slotRun)base={...base,weeks:base.weeks.map((x,k)=>k!==fromWeek?x:{...x,adaptations:[...(x.adaptations??[]),fact('SHORT_RETURN_EASY')]})};
 // The start a return replaces keeps its authority with it (historicalWeekStart reads that start for this week).
 if(fromWeek===w){const was=program.weeks[w];base={...base,weeks:base.weeks.map((x,k)=>k!==w?x:{...x,startBeforeReturn:clone(was.startBeforeReturn??program.stateTrace[w]),startBeforeReturnAuthority:clone((was.startBeforeReturn?was.startBeforeReturnAuthority:was.startAuthority)??null)})};}
 // Re-entry this week starts the week again from the return; re-entry next week is next week's start (C3). The entry is evidence-anchored:
 // the state executed when the interruption began, with its facts (RETURN_ENTRY).
 // The interruption this report declares is a known stop, not unreported training (R7-C G01): its days never make the re-entry ask.
 const next=composeWeeks(ctx,base,{ownStart:true,fromWeek,start:{runState,strengthState},startAuthority:anchoredStart(WEEK_START.RETURN_ENTRY,{eventId:review.event.id,asOf:ctx.asOf}),completedRuns:returnRuns,returnDay:asOfLocal,evidence:evidenceRule(ctx),declared:sep?sep.declared:[{start:pauseStart,end}]});
 if(next.ask)return askOf(next);
 // A named correction cannot move its interruption over the re-entry its return already had (Founder §11, I7): training recorded after that
 // return began (the interruption's first report), on or before the corrected end, would be both re-entry and before or inside the
 // interruption. When the new reading changes a prescription it is asked, never resolved by choosing one story.
 if(ep.relation==='SAME_BREAK'&&ep.basis==='EXPLICIT'){
  const e=episodesOf(program).find(x=>x.id===ep.episode),dayOfObs=o=>o.localDate??localDate(o.observedAt,tz);
  const crossed=(ctx.fullLedger??ctx.ledger).filter(o=>!o.conflicted&&o.context?.sessionId&&(o.actual?.completed===true||Number(o.actual?.minutes)>0)&&Date.parse(o.observedAt)>=Date.parse(e.first.asOf)&&dayOfObs(o)<=end);
  if(crossed.length&&changedSessions(program,{weeks:next.weeks})>0)return {action:'ASK',reason:`This correction puts the interruption first reported on ${e.first.day} from ${pauseStart} to ${end}, but training recorded after its return began (${[...new Set(crossed.map(dayOfObs))].sort().join(', ')}) would then come before or inside it, and both cannot be true: say when the interruption started and ended`,missingInputs:['interruption.startDate','interruption.endDate'],screen};
 }
 const eventSoon=sk.plan.raceWeek!==null&&sk.plan.raceWeek-fromWeek<=3&&sk.plan.raceWeek>=fromWeek;
 // The report records its interruption (InterruptionEpisode, Founder 0.1): its days and start time when stated, its identity and revision, how
 // it relates to the report before and why (basis), the facts it was given (inputHash), the point its state came from and the start it set,
 // which a later, separate interruption starts from. Its clock (asOf) is its report time.
 const proposal=finishProposal(program,sk,next,{eventId:review.event.id,asOf:ctx.asOf,action:'REESTABLISH',fromWeek,interruption:{days,class:cls,...(ownBySport?{classBySport:{RUN:clsRun,STRENGTH:clsStrength},stopBySport:clone(ownBySport)}:{}),nonclinical:true,screen,startDate:pauseStart,endDate:end,...(startedAt?{startedAt}:{}),episode:ep.episode,relation:ep.relation,supersedes:ep.supersedes,basis:ep.basis,revision:ep.revision,inputHash:hash(i),stateAt:at.point,entry:{run:clone(runState),strength:clone(strengthState)},...(ctx.declaredBy?{declaredBy:clone(ctx.declaredBy)}:{}),...(sep?{separateBreaks:sep.record}:{}),...(ctx.notApplied?.length?{notApplied:ctx.notApplied.map(g=>({episode:g.identity,eventId:g.live.eventId,declaredAt:g.live.declaredAt,inputHash:hash(g.live.i),why:'CORRECTION_OF_AN_APPLIED_BREAK_NOT_READ'}))}:{})},demonstrationUsed:!!demoMinutes,horizonsConsidered:HORIZONS});
 return {action:'REESTABLISH',reason:`${sep?`Separate breaks on record are applied now (${sep.record.map(b=>b.startDate+' to '+b.endDate).join('; ')}), each its own interruption; the stop read runs from ${pauseStart} to ${end}${sep.continuous?(sep.record.some(b=>b.stop==='TRAINING_NOT_REESTABLISHED')?' through the training recorded between them, which completed no whole week of the plan (no re-entry)':' with no training recorded between them'):''}${sep.record.some(b=>b.stop==='TRAINING_AFTER')?', and a whole week of the plan executed in full after the earlier one re-entered the athlete':''}${sep.own?`; the break from ${sep.own.startDate} to ${sep.own.endDate} is read as its own return (${sep.own.cls.toLowerCase()}, ${sep.own.days} days), as if applied when training resumed on ${sep.own.returnDay}, because the training after it completed a whole week of the plan in ${['RUN','STRENGTH'].filter(s=>sep.own.reentered[s]).map(s=>s==='RUN'?'running':'strength').join(' and ')}: those weeks are training, not days of the stop${['RUN','STRENGTH'].some(s=>!sep.own.reentered[s])?`, and ${['RUN','STRENGTH'].filter(s=>!sep.own.reentered[s]).map(s=>s==='RUN'?'running':'strength').join(' and ')} continues from that return`:''}`:''}${sep.reread?' (read again with this newer report of the interruption)':''}: `:ctx.declaredBy?`The break reported on ${localDate(ctx.declaredBy.declaredAt,tz)} is on record and applied now: `:''}${cls.toLowerCase()} nonclinical interruption (${days} days): ${cls==='SHORT'?'resume the last completed doses; no step until execution is observed':cls==='MODERATE'?`re-entry from ${demoMinutes?'the current demonstration':'the reviewed entry dose'}, returning to the prior tolerated dose in ${R.moderateStepsToPrior} conditional steps`:'restart from current capacity; prior doses are only a ceiling'}${ownBySport?Object.entries(ownBySport).map(([S,b])=>`; ${S==='RUN'?'running':'strength'} ${b.basis==='F08_REST_BEFORE'?'rested or waited for your check in the days before the break':'had no session planned between the breaks'}, so its own stop runs from ${b.start} (${b.days} days): a ${(S==='RUN'?clsRun:clsStrength).toLowerCase()} return for it`).join(''):''}`,proposal,counterfactuals:[counter('RESUME_PRIOR_PLAN','KEEP',cls==='SHORT','Resuming the planned (higher) week restores dose by elapsed time',{selected:false}),counter('PERCENT_ROLLBACK','ROLLBACK',false,'A universal percentage rollback is not an approved rule'),counter('REESTABLISH','REESTABLISH',true,'Current evidence first, prior tolerance as ceiling',{selected:true}),counter('CLINICAL_ROUTE','CLINICAL',false,'The interruption reason screened nonclinical ('+screen.matched.join(', ')+') and no current clinical flag is present')],horizons:{H0_SESSION:'First sessions back are easy and effort-governed',H1_WEEK:'No quality or heavy loading in the entry step',H2_BLOCK:`Prior dose reached in ${cls==='SHORT'?1:R.moderateStepsToPrior} conditional step(s)`,H3_GOAL_EVENT:eventSoon?'The event is close: the plan aims at completion and cannot catch up missed preparation':'Goal trajectory continues after re-establishment'},missingInputs:[],nextObservation:'Record minutes, effort and next-day function after each return session; any pain, illness or abnormal symptom routes to qualified assessment'};
}
function eventWeekConflict(ctx){
 const {program,sk,w,asOfLocal,review}=ctx,raceWeek=sk.plan.raceWeek,week=program.weeks[w],dates=new Set(Array.isArray(review.changes?.unavailableDates)?review.changes.unavailableDates:[]);
 if(raceWeek===null)return weeklyReview(ctx);
 // The race day itself unavailable is a question about the event, never silently kept (QRE-R6-18).
 if(dates.has(onDate(program.startDate,raceWeek*7+sk.plan.raceDay)))return {action:'ASK',reason:'The race date is marked unavailable; confirm whether the race still happens on that date or the new date',missingInputs:['event.date'],counterfactuals:[counter('KEEP','KEEP',false,'Keeping a race on a day the athlete cannot attend ignores the stated fact'),counter('ASK','ASK',true,'The event date is the athlete’s decision',{selected:true})]};
 const sessions=conflictSessions({...ctx,sk:ctx.skw},week.sessions,dates);
 const changed=sessions.some((s,i)=>s.status!==week.sessions[i].status);
 if(!changed)return {action:'KEEP',reason:'Protect the event horizon: no new load, no catch-up',counterfactuals:[counter('KEEP','KEEP',true,'Freshness and the race come first',{selected:true}),counter('CATCH_UP','CATCH_UP',false,'Catch-up work near the event is never selected')]};
 // The skip is an adaptation of this week (R7-A.1 C4): recorded, so a later re-plan of the week applies it again.
 const proposal=finishProposal(program,sk,adaptThisWeek(ctx,program,w,sessions,adaptation(ctx,'EVENT_WEEK_CONFLICT',{dates:[...dates].filter(d=>typeof d==='string').sort()})),{eventId:review.event.id,asOf:ctx.asOf,action:'SKIP_NO_CATCH_UP',fromWeek:w,throughWeek:w,horizonsConsidered:HORIZONS});
 return {action:'SKIP_NO_CATCH_UP',reason:'Event period conflict: the affected session is skipped, the race and freshness are protected, nothing is stacked',proposal,counterfactuals:[counter('MOVE_INTO_TAPER','MOVE',false,'Moving work closer to the race adds fatigue when it should fall'),counter('SKIP_NO_CATCH_UP','SKIP',true,'Smallest safe change',{selected:true})]};
}
function recovered(ctx){return weeklyReview(ctx,{extraReason:'Recovered label noted; the next step still follows executed evidence'});}
// ---------- V1 Final Closure (Founder, 2026-11-11): the V1 scope ----------
/** The scope marker the V1 entry point passes (v1-index.mjs). */
export const V1_SCOPE='V1';
/** The changes a caller may ask a decision to withhold: custody evaluates the same review without them, keeps the change as a proposal waiting for
 * the athlete, and applies it only when they accept (PCG-V1CIB-F01: moving or rearranging sessions between days is the athlete's act). */
export const WITHHOLDABLE=Object.freeze(['MOVE','LEARNED_REARRANGEMENT']);
/** What V1 does not do on its own, as data the app can show without a rule of its own. */
export const V1_UNAVAILABLE=Object.freeze({TEMPORARY_REDUCTION:Object.freeze({code:'OUTSIDE_V1_SCOPE',capability:'TEMPORARY_REDUCTION',paths:Object.freeze(['MISSED_SESSION','RETURN_AFTER_PAUSE'])})});
/**
 * F08 Situation 1 in V1: the report is screened and nothing else. Any warning sign or exercise-response item answered yes routes to the clinical
 * hold exactly as before (the hold joins the record). A report that leaves a warning sign of its condition unanswered is asked (unknown is never
 * read as no). With every sign answered no, the plan is kept as it is and the answer says so: V1 opens no reduction window, no rung, no return
 * ladder and no chain, and records no temporary-reduction fact. The athlete's own paths stay: a session not done is reported as missed (never
 * made up), and a stop is reported as a break, whose return re-enters conservatively from the executed record.
 */
function temporaryReductionOutsideV1(ctx,kind){
 const {review}=ctx,yes=[...new Set([review.wellbeing,review.wellbeingCheck].flatMap(signsYesIn))];
 if(yes.length)return signRoute(yes);
 // SSCTR V1FC C.1: what the answer says, and never that the athlete is fine to train.
 const {program,asOfLocal}=ctx,ph=program.phases,race=Number.isInteger(ph?.raceWeek)?onDate(program.startDate,ph.raceWeek*7+ph.raceDay):null,near=race&&dayGap(asOfLocal,race)>=0&&dayGap(asOfLocal,race)<=20;
 const paths='You may skip, shorten or stop any session: a missed session is never made up, and the plan does not step up on sessions not done. If you need days off, report a break and the return is planned for you. If symptoms persist or worsen, or any warning sign appears, report it and seek a health professional\'s assessment'+(near?'. Your race is within 20 days: you can mark the race date unavailable or change the event':'');
 if(kind==='WELLBEING_CHECK')return {action:'KEEP',reason:'No temporary reduction is in progress in this version, so there is nothing to check: your plan stays as it is. '+paths,unavailable:V1_UNAVAILABLE.TEMPORARY_REDUCTION,counterfactuals:[counter('KEEP','KEEP',true,'Nothing to check',{selected:true})]};
 // QRE-V1FC-02: the screen is the instrument's own reading (readWellbeing), unchanged: the condition from its vocabulary (it decides which signs are
 // asked), every sign of that condition actively answered, no unrecognized or non-boolean answer. What V1 does not read (the intent, the days, the
 // sports, the region, the return speed) is never asked: a reduction is not offered, so its choices are not needed.
 const w=review.wellbeing&&typeof review.wellbeing==='object'&&!Array.isArray(review.wellbeing)?review.wellbeing:null;
 const read=readWellbeing(w?{...w,intent:'REST',days:WINDOW_DAYS.min,sports:undefined,region:undefined,returnSpeed:undefined,startDate:undefined,endDate:undefined}:w,{today:asOfLocal,programmed:ctx.programmedSports});
 if(read.clinical)return read.clinical;
 if(read.ask)return {action:'ASK',reason:read.ask.missingInputs.some(k=>k.startsWith('wellbeing.warningSigns'))?'Answer each warning sign (yes or no): an unanswered sign is never read as no':read.ask.reason,missingInputs:read.ask.missingInputs};
 return {action:'KEEP',reason:'You told us you are not at 100% and answered no to every warning sign. This version does not adjust the plan for feeling under par, so your plan stays as it is. '+paths,unavailable:V1_UNAVAILABLE.TEMPORARY_REDUCTION,
  counterfactuals:[counter('REDUCE','REDUCE',false,'A temporary reduction with its return is outside this version: no dose is invented for it'),counter('KEEP','KEEP',true,'The plan is kept; the athlete skips or stops by their own report',{selected:true})]};
}
const HANDLERS={EXERCISE_SUBSTITUTION:exerciseSubstitution,WEEKLY_REVIEW:weeklyReview,MISSED_SESSION:missedSession,PARTIAL_SESSION:ctx=>weeklyReview(ctx,{extraReason:'Partial execution counts only what was done; the next comparable step repeats'}),UNDERPERFORMANCE:performanceSignal,PROGRESSION_NOT_TOLERATED:performanceSignal,OVERPERFORMANCE:performanceSignal,PROGRESSION_TOO_EASY:performanceSignal,LOCAL_FATIGUE:fatigue,SYSTEMIC_FATIGUE:fatigue,SCHEDULE_CHANGE:scheduleChange,UNAVAILABLE_DAY:unavailableDay,DOUBLE_CONFLICT:doubleConflict,EQUIPMENT_CHANGE:equipmentChange,GOAL_CHANGE:goalChange,EVENT_DATE_CHANGE:goalChange,RETURN_AFTER_PAUSE:returnAfterPause,EVENT_WEEK_CONFLICT:eventWeekConflict,RECOVERED:recovered,PREFERENCE_CHANGE:preferenceChange,NOT_FEELING_100:notFeeling100,WELLBEING_CHECK:wellbeingCheck,READINESS_DECLARATION:readinessRestart};
