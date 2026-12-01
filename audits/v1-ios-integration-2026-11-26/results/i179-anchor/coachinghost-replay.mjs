// #179 (CCP-ANCHOR-1): the Swift-encoded intakes of AnchorEngineReplayTests (replay-anchor-input-swift-encoded.json, written by
// `CCP_ONB_REPLAY_DIR=… swift test --filter AnchorEngineReplayTests`) through the CoachingHost app facade (front A, entry.mjs: the surface the
// Swift host calls), each into a fresh in-memory store; prints what the engine stored from each: the recent run it read and its disclosure.
// Run from the repository root: node audits/v1-ios-integration-2026-11-26/results/i179-anchor/coachinghost-replay.mjs
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
const HERE=path.dirname(fileURLToPath(import.meta.url));
const {api:F}=await import(path.resolve(HERE,'../../../../ios/Packages/CoachingHost/facade/entry.mjs'));
const input=JSON.parse(fs.readFileSync(path.join(HERE,'replay-anchor-input-swift-encoded.json'),'utf8'));
globalThis.__chTestMode=true;globalThis.__chIdSeq=0;
const find=(o,k)=>{if(!o||typeof o!=='object')return undefined;if(k in o)return o[k];for(const v of Object.values(o)){const r=find(v,k);if(r!==undefined)return r;}return undefined;};
for(const c of input.cases){
 const docs=new Map();
 globalThis.__chstore={load:id=>docs.get(id)??null,raw:id=>docs.get(id)??null,commit:(id,v,none,text)=>{const cur=docs.has(id)?JSON.parse(docs.get(id)).version:null;if(cur!==(none?null:v))return JSON.stringify({conflict:true});docs.set(id,text);return JSON.stringify({ok:true});},
  remove:id=>{docs.delete(id);},tombstone:()=>null,tombstoneOf:()=>null,setRaw:(id,t)=>{docs.set(id,t);}};
 const req=c.steps[0].intake, id=req.answers?.athlete?.id??req.athlete?.id??'swift-a';
 const o=JSON.parse(F.open(JSON.stringify({athleteId:id,keyRef:'i179-synthetic-key',store:'native',anchor:'none',ids:'shared'}))); // gitleaks:allow — 'i179-synthetic-key' is a synthetic store key reference for this replay, not a secret
 const clock=Date.parse(req.asOf+'T12:00:00-03:00');
 const r=JSON.parse(F.onboard(JSON.stringify({intake:req,consents:{COACHING:true,HEALTH_SIGNALS:false,LEARNING:true},clientRequestId:c.name}),clock));
 const doc=[...docs.values()].map(t=>{try{return JSON.parse(t);}catch{return null;}}).find(d=>find(d,'recentRun'));
 const anchor=(req.answers?.athlete??req.athlete).performanceAnchors?.[0]??{};
 console.log(JSON.stringify({case:c.name,opened:o.ok,onboard:r.ok,planOutcome:r.planOutcome??r.outcome?.status??null,
  anchorSent:{sport:anchor.sport??null,completed:anchor.completed??null,durationMinutes:anchor.durationMinutes??null,tolerated:anchor.tolerated??null},
  engineRecentRun:find(doc,'recentRun')??null,raceDisclosed:JSON.stringify(find(doc,'uncertainty')??[]).includes('performanceAnchors')}));
}
