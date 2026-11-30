// Builds the facade e2e-runner input for FD-16 (enroll, then the plan and the logged entries three days later, nothing reported). The intake is
// the synthetic athlete A of the AIF harness; the runner encodes nothing else.
import fs from 'node:fs';
const R=new URL('../../../../../',import.meta.url);
const {athleteA}=await import(new URL('CoachingCore/test/v1int-helpers.mjs',R));
const intake=athleteA({weeks:8,id:'i135-fd16'});
fs.writeFileSync(new URL('runner-fd16-input.json',import.meta.url),JSON.stringify({cases:[{name:'i135-fd16',athleteId:'i135-fd16',steps:[
 {at:'2026-11-14 12:00',op:'enroll',intake},{at:'2026-11-19 12:00',op:'plan'},{op:'logged'}]}]}));
