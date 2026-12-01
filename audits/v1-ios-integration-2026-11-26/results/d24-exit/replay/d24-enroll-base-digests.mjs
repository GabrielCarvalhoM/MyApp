// CCP-D24 (#125): the enrolment answers (and stored documents) of the cases test/v1ccpd24-retention-return.test.mjs pins as unchanged when no
// retentionReturn is sent, on a given repo root; with --write, the digest file the test reads. Run it on the runtime before CCP-D24 (AMENDMENT-4).
// Usage: node d24-enroll-base-digests.mjs <repo root> [--write <digests.json>]
import fs from 'node:fs';
import {createHash} from 'node:crypto';
const ROOT=process.argv[2],out=process.argv[3]==='--write'?process.argv[4]:null;
const {athlete,athleteA}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const CASES={plain:i=>i,clinical:i=>{i.athlete.eligibility.pain=true;},unconfirmed:i=>{delete i.athlete.eligibility.status;},pregnancy:i=>{i.athlete.specialPopulation=['PREGNANCY'];},noHealthConsent:i=>i};
const sha=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex'),digests={};
for(const [name,edit] of Object.entries(CASES)){const id='d24-base-'+name,t=athlete({id,weeks:8}),i=athleteA({weeks:8,id});edit(i);
 const a=t.it.enroll({actor:t.actor,intake:i,consents:{COACHING:true,HEALTH_SIGNALS:name!=='noHealthConsent',LEARNING:true}}),stored=t.store.raw(id);
 digests[name]=sha({answer:a,stored:stored??null});console.log(`${name.padEnd(16)} ${a.status} enrolled=${a.enrolled} stored=${stored?'yes':'no'}`);}
if(out){fs.writeFileSync(out,JSON.stringify({schema:'REPMILE-CCPD24-ENROLL-BASE-1',note:'sha256 of {answer, stored document} of each enrolment without retentionReturn, computed by audits/v1-ios-integration-2026-11-26/results/d24-exit/replay/d24-enroll-base-digests.mjs on the runtime before CCP-D24 (REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4, 71b6b14)',cells:Object.keys(digests).length,digests},null,1)+'\n');console.log('written '+out);}
