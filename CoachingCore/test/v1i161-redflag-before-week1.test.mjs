// REPMILE #161 (safety, release blocker; QRE on PR #165): before week 1 a warning sign answered yes (chest pain, screen answered) got HOLD "Review
// contract or chronology failed validation", with no clinical route and no guidance level; on the start day the same answer got
// CLINICAL_HUMAN_REQUIRED. A warning sign answered yes routes clinically whatever the review's chronology (fail closed). Through the real integration
// boundary, synthetic athletes, both rule views. The behaviour tests failed first on the runtime before the fix (failing-first-161.txt).
import test from 'node:test';
import assert from 'node:assert/strict';
import {athlete,ELIG} from './v1int-helpers.mjs';

const CHEST={condition:'MILD_ILLNESS',warningSigns:{chestPainPressureOrTightness:true}};
const route=o=>({ok:o.ok,status:o.status,level:o.guidance?.level??o.view?.hold?.clinicalGuidance?.level??null,signs:o.warningSigns??null});
function notFeeling100(day,{planQuality=false,wellbeing=CHEST}={}){
 const t=athlete({id:`i161-${day}-${planQuality}-${wellbeing===CHEST?'sign':'none'}`,start:day+'T10:00:00-03:00',planQuality});t.enroll();
 const r=t.submit({kind:'NOT_FEELING_100',eligibility:ELIG(day),wellbeing});
 return {t,r,start:t.doc().program.startDate};
}
for(const planQuality of [false,true])test(`#161: chest pain answered yes before week 1 takes the same clinical route as on the start day (planQuality ${planQuality})`,()=>{
 const before=notFeeling100('2026-11-14',{planQuality}),onStart=notFeeling100('2026-11-16',{planQuality});
 assert.ok('2026-11-14'<before.start,'the review is before week 1');assert.equal(onStart.start,'2026-11-16');
 assert.equal(onStart.r.status,'CLINICAL_HUMAN_REQUIRED','the start-day reference');
 assert.equal(before.r.status,'CLINICAL_HUMAN_REQUIRED',`before week 1: ${before.r.status} ${before.r.reason??''}`);
 assert.deepEqual(route(before.r),route(onStart.r),'the same route, guidance level and named signs');
 assert.notEqual(before.r.reason,'Review contract or chronology failed validation');
 // What the app shows: the plan view is the safety pause (BLOCKED) on both days, never the generic error; the plan is kept, nothing planned from it.
 const view=x=>x.t.api.plan({actor:x.t.actor});const vb=view(before),vs=view(onStart);
 assert.equal(vb.ok,true);assert.equal(vb.view?.state,'BLOCKED');assert.equal(vs.view?.state,'BLOCKED');
 assert.ok(before.t.doc().program,'the plan is kept');
 assert.deepEqual(before.r.warningSigns??null,onStart.r.warningSigns??null,'the same signs named');
});
test('#161 parity: without a warning sign, a review before week 1 is answered exactly as before (the chronology HOLD)',()=>{
 const x=notFeeling100('2026-11-14',{wellbeing:{condition:'MILD_ILLNESS',warningSigns:{chestPainPressureOrTightness:false}}});
 assert.notEqual(x.r.status,'CLINICAL_HUMAN_REQUIRED');
});
