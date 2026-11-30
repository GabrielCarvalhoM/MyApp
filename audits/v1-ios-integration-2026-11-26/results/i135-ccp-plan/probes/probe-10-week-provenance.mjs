// Probe 10 (FD-7): week-start provenance across the plan, and whether a review's disclosures reach the answer or the record.
const R=new URL('../../../../../',import.meta.url).href;
const {athlete,at,ELIG,addDays}=await import(R+'CoachingCore/test/v1int-helpers.mjs');
let seq=0;const t=athlete({newId:p=>`${p}_${String(++seq).padStart(6,'0')}`,id:'probe-10',weeks:8});t.enroll();
const show=()=>t.doc().program.weeks.map(w=>`${w.index}:${w.phase}/${w.startAuthority?.RUN?.provenance??'-'}`).join(' ');
console.log('after enroll   ',show());
for(const k of [0,1]){const w=t.doc().program.weeks[k],sun=addDays(w.startDate,6);t.set(sun,'20:00');
 const obs=t.sessions(k).map(s=>({...t.form(s),observedAt:at(s.date,'07:40')}));
 const r=t.submit({kind:'WEEKLY_REVIEW',eligibility:ELIG(sun),observations:obs});
 console.log(`after review w${k}`,show());
 console.log('   answer keys:',Object.keys(r).sort().join(','),'| disclosures in answer:',JSON.stringify(r.disclosures??r.decision?.disclosures??null)?.slice(0,200));}
const doc=t.doc();console.log('record carries "disclosures":',JSON.stringify(doc).includes('"disclosures"'),'| program.negotiation ids:',(doc.program.negotiation??[]).map(n=>n.id).join(','));
console.log('weekPlan-equivalent fields per week (record):',Object.keys(doc.program.weeks[2]).sort().join(','));
console.log('week 2 contextualPriority',JSON.stringify(doc.program.weeks[2].contextualPriority),'| block',JSON.stringify(doc.program.blocks.find(b=>b.id===doc.program.weeks[2].blockId)?.family));
const walk=(o,path='')=>{if(!o||typeof o!=='object')return [];return Object.entries(o).flatMap(([k,v])=>k==='disclosures'?[path+'.'+k+' = '+JSON.stringify(v).slice(0,160)]:walk(v,path+'.'+k));};
console.log(walk(doc).slice(0,6).join('\n'));
