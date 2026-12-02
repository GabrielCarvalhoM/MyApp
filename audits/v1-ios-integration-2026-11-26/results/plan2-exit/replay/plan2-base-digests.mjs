// CCP-PLAN-2 phase A (#151): the digest of every first plan of the plan-quality matrix profiles, made by the CoachingCore at the root given as the
// first argument (the 6030aee7 base snapshot, or the amended tree), with no options (the R6 view). Usage: node plan2-base-digests.mjs <CoachingCore root>
import path from 'node:path';
import {createHash} from 'node:crypto';
import {pathToFileURL} from 'node:url';
const root=path.resolve(process.argv[2]??'CoachingCore');
const S=await import(pathToFileURL(path.join(root,'src/v1-safety-index.mjs')).href);
const {PROFILES}=await import(new URL('../../../../../CoachingCore/test/v1plan2-profiles.mjs',import.meta.url).href);
const digest=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex');
const digests=Object.fromEntries(Object.entries(PROFILES).map(([k,i])=>[k,digest(S.generateProgram(structuredClone(i)))]));
console.log(JSON.stringify({engine:'R6 view, no options',profiles:Object.keys(digests).length,digests},null,1));
