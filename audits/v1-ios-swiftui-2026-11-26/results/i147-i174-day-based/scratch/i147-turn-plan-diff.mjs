// #147 B: the plan with PM/AM turns vs "" turns for Lucas (real CoachingCore, read-only). Usage: node i147-turn-plan-diff.mjs <repo root>
const ROOT=process.argv[2];
const {athlete}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const fs=await import('node:fs');
const src=fs.readFileSync(ROOT+'/audits/v1-ios-swiftui-2026-11-26/results/i147-i174-day-based/scratch/i147-turnless-replay.mjs','utf8');
const golden=JSON.parse(src.match(/const golden=(\{.*\});/)[1]);
let seq=0;const newId=p=>`${p}_${String(++seq).padStart(6,'0')}`;
const env=a=>({version:'R6-INTAKE-1',synthetic:true,purpose:'SHADOW_REFERENCE',asOf:'2026-10-24',startDate:a.startDate,weeks:a.weeks,timezoneOffsetMinutes:-180,learningConsent:false,athlete:a.athlete,schedule:a.schedule});
const run=(rt,st)=>{const a=JSON.parse(JSON.stringify(golden));a.schedule.runTurn=rt;a.schedule.strengthTurn=st;const t=athlete({newId,id:'d'+rt+st,weeks:8,start:'2026-10-24T12:00:00-03:00'});
 t.api.onboard({actor:t.actor,intake:env(a),consents:{COACHING:true,HEALTH_SIGNALS:true,LEARNING:false},clientRequestId:'x'});
 return t.doc().program.weeks.map(w=>w.sessions.map(s=>`${s.date} ${s.sport} ${s.role} ${s.prescription?.family??''} ${s.prescription?.durationMinutes??''}`).sort());};
const a=run('PM','AM'),b=run('','');
a.forEach((w,i)=>{const x=w.filter(s=>!b[i].includes(s)),y=b[i].filter(s=>!w.includes(s));if(x.length||y.length)console.log("week",i+1,"\n  PM/AM only:",x,"\n  \"\" only:",y);});
