import fs from 'node:fs';
import {hash} from './value.mjs';
import {programAuthority as r5ProgramAuthority} from './r5-authority.mjs';
import {eventExtensionAuthority,extendPolicy} from './v1-events.mjs';

const read=url=>fs.existsSync(url)?JSON.parse(fs.readFileSync(url,'utf8').replace(/^﻿/,'')):null;
export const POLICY_URL=new URL('../r6/PROGRAM_POLICY_R6.json',import.meta.url);
export const REVIEW_URL=new URL('../../audits/domain-coaching-r6-2026-10-26/reviews/ssctr-policy-review.json',import.meta.url);
export function loadR6Policy(){return read(POLICY_URL);}
const ENABLING={APPROVE:'APPROVED',APPROVE_WITH_CONDITIONS:'APPROVED',LIMITED_REVERSIBLE_RECOMMENDATION:'LIMITED'};
const EVIDENCE={APPROVED:['WELL_SUPPORTED','SUPPORTED_WITH_LIMITS'],LIMITED:['SUPPORTED_WITH_LIMITS','PLAUSIBLE_BUT_UNCERTAIN']};
/**
 * Per-boundary activation. Only an independent current record bound to the exact policy hash enables a boundary;
 * everything else fails closed. Conditions travel with the record for the trace.
 */
export function r6Authority(options={}){
 // V1 Final Closure: the event extension (5K, marathon) travels with the authority, and its values are read through the same operational view. The
 // policy hash stays the R6 policy's: the extension is bound by its own hash and its own records (v1-events.mjs).
 const a=baseAuthority(options);if(!a?.policy)return a;
 const ext=a.eventExtension??eventExtensionAuthority(options);
 // CCP-PLAN-2 phase A (#151): with `planQuality:true` the plan-quality values are read through the same operational view; the R6 policy and its
 // hash are unchanged. Without it the view is the R6 one, byte for byte (the pinned R6 suites); the integration boundary passes it on every call.
 const pq=options.planQuality===true?PLAN_QUALITY:null;
 return {...a,policy:planQualityPolicy(extendPolicy(a.policy,ext),pq),eventExtension:ext};
}
/**
 * CCP-PLAN-2 phase A (#151; SSCTR #151 records SSCTR-I151-RUNQ, -RUNVOL and -STRDOSE, all APPROVE_WITH_CONDITIONS; Founder direction 01/12: weekly
 * structured run for GENERAL and REGULAR). The plan-quality amendment in one place: the planner reads it as `op.planQuality`, and only the values
 * named here differ from the R6 policy. Safety, eligibility, clinical gates, the single-run ceiling, the long-run share cap, one progression step
 * per week and every other R6 quality gate are not flexed. Read only with `planQuality:true` in the engine options; without it the R6 view is unchanged.
 */
export const PLAN_QUALITY=Object.freeze({
 version:'CCP-PLAN-2A',
 records:Object.freeze(['SSCTR-I151-RUNQ','SSCTR-I151-RUNVOL','SSCTR-I151-STRDOSE']),
 run:Object.freeze({
  // RUNQ: GENERAL and REGULAR admitted to the structured run (every other R6 gate unchanged: class, >= 3 run days, executed easy weeks first,
  // at most one a week, never next to the long run, effort cues only). Weekly for non-race goals is the Founder's choice (RUNQ: FLEXED FOR EXPERIENCE).
  qualityGoals:Object.freeze(['RACE','PERFORMANCE','GENERAL','REGULAR']),
  // RUNQ: strides from week 1 for established runners (FLEXED FOR EXPERIENCE).
  stridesFromWeekOneClasses:Object.freeze(['EASY_CURRENT','QUALITY_FAMILIAR']),
  // RUNVOL: GENERAL and REGULAR long-run targets up to 75 min; still capped by the declared long-run minutes (athlete agency).
  longRunTargets:Object.freeze({GENERAL:75,REGULAR:75})
 }),
 strength:Object.freeze({
  // STRDOSE: main-compound defaults by goal for non-novices; RIR 1-3, never to failure by default, at most 4 sets. MAINTAIN is unchanged.
  goalDoses:Object.freeze({
   GENERAL:Object.freeze({reps:8,repRange:Object.freeze([8,10]),sets:3,maxSets:4,targetRir:3,startRir:3,mode:'REPS_THEN_LOAD'}),
   HYPERTROPHY:Object.freeze({reps:8,repRange:Object.freeze([8,10]),sets:3,maxSets:4,targetRir:2,startRir:3,mode:'REPS_THEN_LOAD'}),
   STRENGTH:Object.freeze({reps:5,repRange:Object.freeze([4,6]),sets:4,maxSets:4,targetRir:2,startRir:3,mode:'LOAD'}),
   RUNNING_SUPPORT:Object.freeze({reps:8,repRange:Object.freeze([6,10]),sets:3,maxSets:3,targetRir:3,startRir:3,mode:'REPS_THEN_LOAD'})
  }),
  // STRDOSE: accessory rows by exercise kind (secondary compound 3x10-12, isolation and stability 3x12-15), never above the goal's sets.
  accessoryDoses:Object.freeze({
   SECONDARY_COMPOUND:Object.freeze({reps:10,repRange:Object.freeze([10,12]),sets:3,maxSets:3}),
   ISOLATION:Object.freeze({reps:12,repRange:Object.freeze([12,15]),sets:3,maxSets:3})
  }),
  // STRDOSE: no establishment week for people who already train (FAMILIAR_UNKNOWN_LOAD); a first exposure ramps the load in session, then the
  // full default sets at RIR >= 3 (FLEXED FOR EXPERIENCE); a lower-body first exposure the day before a key run uses one set fewer.
  establishmentWeekForFamiliar:false,
  firstExposureMinimumRir:3,
  firstExposureLowerBeforeKeyRunSetReduction:1,
  // STRDOSE: complete beginners, after technique practice, 2 sets of 12-15 at a light load with RIR >= 4; the default count by the end of the
  // first block (the R6 first-block cap of two sets, then the default).
  beginner:Object.freeze({sets:2,reps:12,repRange:Object.freeze([12,15]),minimumRir:4})
 })
});
/**
 * CCP-PLAN-2 phase A (SSCTR recheck P1): a plan made under the view says so (`ruleView`). A caller that states no `planQuality` reviews it under the
 * view it was made with, so a plan-quality plan is never reviewed under R6 by a caller that only forgot the flag; an explicit flag decides.
 */
export const viewOptions=(program,options={})=>options.planQuality===undefined&&program?.ruleView===PLAN_QUALITY.version?{...options,planQuality:true}:options;
const viewed=new WeakMap();
/** The operational view with the plan-quality values (cached per policy object), or the view unchanged without them. */
export function planQualityPolicy(policy,pq=PLAN_QUALITY){
 if(!pq||!policy?.operational)return policy;
 if(viewed.has(policy))return viewed.get(policy);
 const op=policy.operational,R=op.run,S=op.strength;
 const out={...policy,operational:{...op,planQuality:pq,run:{...R,longRunTargets:{...R.longRunTargets,...pq.run.longRunTargets}},strength:{...S,goalDoses:{...S.goalDoses,...pq.strength.goalDoses}}}};
 viewed.set(policy,out);return out;
}
function baseAuthority(options={}){
 if(options.authority)return options.authority;
 const policy=options.policy??loadR6Policy(),review=options.review??read(REVIEW_URL),policyHash=policy?hash(policy):null;
 const approved={},records=[];
 for(const id of policy?.scientificBoundaryIds??[]){
  const r=review?.records?.find(x=>x.boundaryId===id&&x.policyHash===policyHash&&x.independent===true&&ENABLING[x.disposition]&&EVIDENCE[ENABLING[x.disposition]].includes(x.evidenceStatus)&&x.sourceIds?.length);
  if(r){approved[id]=ENABLING[r.disposition];records.push({boundaryId:id,disposition:r.disposition,evidenceStatus:r.evidenceStatus,conditions:r.conditions??[],reviewId:r.reviewId??null});}
 }
 const r5=r5ProgramAuthority();
 return {valid:!!policy&&Object.keys(approved).length>0,policy,policyHash,approved,records,r5Valid:r5.valid,r5PolicyHash:r5.policyHash,source:'CURRENT_INDEPENDENT_REVIEW'};
}
export const allows=(authority,id)=>!!authority?.approved?.[id];
