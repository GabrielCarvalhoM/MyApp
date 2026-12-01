// CCP-PLAN-2 phase A (#151; Founder addendum 01/12, plan-quality matrix): the synthetic profiles of the plan-quality matrix (not a test file).
// Each is an R6 intake of one synthetic athlete; no personal data. Shared by v1plan2-quality-matrix.test.mjs and the base-digest replay.
const TODAY='2026-11-25',START='2026-11-30';
export const ELIG=Object.freeze({status:'NONCLINICAL_CONFIRMED',assessedAt:TODAY,pain:false,persistentPain:false,injury:false,illness:false,functionalLimitation:false,clinicalConcern:false});
const FULL_GYM=['BARBELL','BENCH','DUMBBELLS','KETTLEBELL','MACHINES','BANDS','PULL_UP_BAR','RACK'];
/** One intake: an intermediate hybrid athlete by default (the old onboarding's shape), every field overridable. */
export function intake({id='plan2',runGoal='GENERAL',event=null,strengthGoal='RUNNING_SUPPORT',runMonths=10,strengthMonths=10,
 recent={strengthDaysPerWeek:3,runDaysPerWeek:3,runMinutesPerWeek:150,longestRunMinutes:60},strengthDays=[0,2,4],runDays=[1,3,5],longRunDay=5,
 runMinutes=45,strengthMinutes=60,longRunMinutes=80,equipment=FULL_GYM,weeks=16,athlete={},schedule={}}={}){
 return {version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:TODAY,startDate:START,weeks,timezoneOffsetMinutes:-180,learningConsent:true,
  athlete:{id,ageYears:34,eligibility:{...ELIG},specialPopulation:[],strengthTrainingMonths:strengthMonths,runTrainingMonths:runMonths,exerciseRotationPreference:'COACH_DECIDES',
   goals:{run:{kind:runGoal,...(event?{event}:{})},strength:strengthGoal},equipment,recent,performanceAnchors:[],...athlete},
  schedule:{strengthDays,strengthMinutes,runDays,runMinutes,longRunMinutes,longRunDay,runTurn:'AM',strengthTurn:'PM',...schedule}};
}
const NONE_RECENT={strengthDaysPerWeek:0,runDaysPerWeek:0,runMinutesPerWeek:0,longestRunMinutes:0};
const THRESHOLD_KNOWN=[{prescription:{modality:'RUN',family:'THRESHOLD',durationMinutes:45,warmupMinutes:10,cooldownMinutes:10,work:{repetitions:3,workMinutes:6,recoveryMinutes:2}},current:true,familiar:true,tolerated:true,observedAt:'2026-11-18'}];
/** The matrix (Founder addendum 01/12): experience, goals, 2 to 6 days, short and long sessions, limited and full equipment. */
export const PROFILES=Object.freeze({
 COMPLETE_BEGINNER:intake({id:'p-beginner',runMonths:0,strengthMonths:0,recent:NONE_RECENT,strengthGoal:'GENERAL'}),
 NEW_RUNNER_WHO_LIFTS:intake({id:'p-newrunner',runMonths:1,recent:{strengthDaysPerWeek:3,runDaysPerWeek:1,runMinutesPerWeek:30,longestRunMinutes:30}}),
 INTERMEDIATE_HYBRID:intake({id:'p-intermediate'}),
 LIFTER_STARTING_TO_RUN:intake({id:'p-lifter',runMonths:0,strengthMonths:48,strengthGoal:'STRENGTH',recent:{strengthDaysPerWeek:4,runDaysPerWeek:0,runMinutesPerWeek:0,longestRunMinutes:0},strengthDays:[0,1,3,4],runDays:[2,5],longRunDay:5}),
 CONSISTENT_HYBRID:intake({id:'p-hybrid',runGoal:'REGULAR',strengthGoal:'HYPERTROPHY',runMonths:36,strengthMonths:36,recent:{strengthDaysPerWeek:3,runDaysPerWeek:4,runMinutesPerWeek:200,longestRunMinutes:75},runDays:[1,2,4,6],longRunDay:6,strengthDays:[0,2,4],athlete:{knownRuns:THRESHOLD_KNOWN}}),
 GENERAL_CONDITIONING:intake({id:'p-general',strengthGoal:'GENERAL',runMinutes:30,longRunMinutes:45,recent:{strengthDaysPerWeek:2,runDaysPerWeek:2,runMinutesPerWeek:60,longestRunMinutes:30},runDays:[1,3,5]}),
 HYPERTROPHY_PLUS_RUNNING:intake({id:'p-hyper',strengthGoal:'HYPERTROPHY',strengthDays:[0,1,3,4],runDays:[2,5],longRunDay:5}),
 BETTER_RUNNER_NO_RACE:intake({id:'p-perf',runGoal:'PERFORMANCE',runDays:[0,2,4,6],longRunDay:6,strengthDays:[1,3]}),
 RACE_10K:intake({id:'p-10k',runGoal:'RACE',event:{kind:'10K',date:'2027-03-20'}}),
 RACE_HALF:intake({id:'p-half',runGoal:'RACE',event:{kind:'HALF_MARATHON',date:'2027-03-20'},longRunMinutes:120,recent:{strengthDaysPerWeek:2,runDaysPerWeek:4,runMinutesPerWeek:220,longestRunMinutes:80},runDays:[0,2,4,6],longRunDay:6,strengthDays:[1,3]}),
 TWO_DAYS_EACH:intake({id:'p-two',strengthDays:[1,4],runDays:[2,6],longRunDay:6}),
 SIX_DAYS:intake({id:'p-six',strengthDays:[0,2,4],runDays:[1,3,5,6],longRunDay:6,strengthGoal:'GENERAL'}),
 SHORT_SESSIONS:intake({id:'p-short',strengthMinutes:30,runMinutes:30,longRunMinutes:45}),
 LONG_SESSIONS:intake({id:'p-long',strengthMinutes:75,runMinutes:60,longRunMinutes:100,recent:{strengthDaysPerWeek:3,runDaysPerWeek:3,runMinutesPerWeek:180,longestRunMinutes:75}}),
 BODYWEIGHT_ONLY:intake({id:'p-bw',equipment:[]}),
 HOME_DUMBBELLS:intake({id:'p-db',equipment:['DUMBBELLS','BENCH']}),
 LONG_RUN_CAPPED_BY_TIME:intake({id:'p-capped',longRunMinutes:60}),
 FIRST_LOWER_BEFORE_LONG:intake({id:'p-before-long',strengthDays:[0,4],runDays:[1,3,5],longRunDay:5})
});
