// CCP-D24 (#125) replay through the real integration boundary (createIntegration -> custody -> CoachingCore), synthetic athletes, in-memory store:
// an athlete retained at onboarding (pain "Sim": CLINICAL, nothing stored, or the status unconfirmed: ASK) returns with retentionReturn.
// Each check states what CCP-D24 requires. On the runtime before CCP-D24 the block is ignored (a plain first plan): the checks fail.
// Usage: node d24-replay.mjs <repo root>   (read-only)
const ROOT=process.argv[2];
const {athlete,athleteA}=await import(ROOT+'/CoachingCore/test/v1int-helpers.mjs');
const {READINESS_SIGNS}=await import(ROOT+'/CoachingCore/src/v1-f08.mjs');
const NO=Object.fromEntries(READINESS_SIGNS.map(k=>[k,false])),C={COACHING:true,HEALTH_SIGNALS:true,LEARNING:true};
let n=0,fails=0,passes=0;const check=(l,ok)=>{console.log(`  ${ok?'PASS':'FAIL'} ${l}`);ok?passes++:fails++;};
const rr=()=>({readiness:{warningSigns:{...NO},declaredRecovered:true,sports:{RUN:{ready:true},STRENGTH:{ready:true,restrictions:[]}}}});
const say=a=>a.ok?`${a.status}${a.guidance?' '+a.guidance.level:''}${a.missingInputs?.length?' missing='+JSON.stringify(a.missingInputs):''}${a.release?' release='+a.release.basis:''} enrolled=${a.enrolled}`:'refused '+a.error.code;
function retained(first=i=>{i.athlete.eligibility.pain=true;}){const id='d24r-'+(++n),t=athlete({id,weeks:8}),i=athleteA({weeks:8,id}),h=JSON.parse(JSON.stringify(i));first(h);
 const r=t.it.enroll({actor:t.actor,intake:h,consents:C});t.first=r;t.back=x=>t.it.enroll({actor:t.actor,intake:i,consents:C,retentionReturn:x});return t;}
const stored=t=>t.store.raw(t.id)!==null;
console.log('=== 1 urgent first (chest pain "Sim", everything else unanswered)');
{const t=retained(),a=t.back({readiness:{warningSigns:{chestPainPressureOrTightness:true}}});console.log('  retained: '+say(t.first)+' | return: '+say(a));check('CLINICAL_HUMAN_REQUIRED at URGENT_CARE_ADVISED, nothing stored',a.status==='CLINICAL_HUMAN_REQUIRED'&&a.guidance?.level==='URGENT_CARE_ADVISED'&&!stored(t));}
console.log('=== 2 a "Sim" mid-form (swelling), the rest answered');
{const t=retained(),x=rr();x.readiness.warningSigns.swelling=true;const a=t.back(x);console.log('  '+say(a));check('retention kept at PROFESSIONAL_ASSESSMENT with the sign named, nothing stored',a.status==='CLINICAL_HUMAN_REQUIRED'&&a.guidance?.level==='PROFESSIONAL_ASSESSMENT'&&a.warningSigns?.[0]==='swelling'&&!stored(t));}
console.log('=== 3 missing answers (fever unanswered, strength readiness unanswered)');
{const t=retained(),x=rr();delete x.readiness.warningSigns.feverOrChills;delete x.readiness.sports.STRENGTH;const a=t.back(x);console.log('  '+say(a));check('ASK listing only the missing items, nothing stored',a.status==='ASK'&&a.missingInputs?.length===2&&!stored(t));}
console.log('=== 4 not recovered');
{const t=retained(),x=rr();x.readiness.declaredRecovered=false;const a=t.back(x),b=t.back(x);console.log('  '+say(a));check('NOT_READY_TO_RETURN twice (no ASK loop), nothing stored',a.status==='NOT_READY_TO_RETURN'&&b.status==='NOT_READY_TO_RETURN'&&!stored(t));}
console.log('=== 5 a single sport ready (strength not ready)');
{const t=retained(),x=rr();x.readiness.sports.STRENGTH={ready:false};const a=t.back(x),p=a.enrolled?t.doc().program:null;console.log('  '+say(a)+(p?` notReady=${JSON.stringify(p.canonical.restart?.notReady)} strength=${p.capability.strength.programmed}`:''));
 check('PROPOSED with running only, strength left out',a.status==='PROPOSED'&&p?.capability.strength.programmed===false&&JSON.stringify(p?.canonical.restart?.notReady)==='["STRENGTH"]');}
console.log('=== 6 ONBOARDING_UNCONFIRMED (the onboarding status never confirmed: ASK), returning with the full instrument');
{const t=retained(i=>{delete i.athlete.eligibility.status;}),a=t.back(rr());console.log('  retained: '+say(t.first)+' | return: '+say(a));check('PROPOSED through the same path, fromRetention',a.status==='PROPOSED'&&t.doc().program.canonical.restart?.fromRetention===true);}
console.log('=== 7 the release: a MODERATE-floored first plan with the declaration stored');
{const plain=athlete({id:'d24r-plain',weeks:8});plain.it.enroll({actor:plain.actor,intake:athleteA({weeks:8,id:'d24r-plain'}),consents:C});
 const t=retained(),a=t.back(rr()),doc=a.enrolled?t.doc():null,row=doc?t.rows().find(r=>r.fact==='READINESS_DECLARED'):null,p=doc?.program;
 console.log('  '+say(a)+(p?` run class ${p.capability.run.class} (the same athlete without the return: ${plain.doc().program.capability.run.class}); strength returnFloor=${p.capability.strength.returnFloor}, known=${p.capability.strength.known.length}; row origin=${row?.origin} eventId=${row?.eventId===a.release?.readinessEventId?'= release':'?'}`:''));
 check('PROPOSED, release {READINESS_DECLARATION}, declaration row sealed with its origin and no cause, restart.readinessEventId = the row',a.status==='PROPOSED'&&a.release?.basis==='READINESS_DECLARATION'&&row?.origin==='ONBOARDING_RETENTION'&&p?.canonical.restart.readinessEventId===row.eventId&&!('reason' in row));
 check('the MODERATE floor: run RESTART (EASY_CURRENT without the return), declared strength loads not used',p?.capability.run.class==='RESTART'&&plain.doc().program.capability.run.class==='EASY_CURRENT'&&p?.capability.strength.returnFloor===true&&p?.capability.strength.known.length===0);}
console.log(`RESULT: ${passes} pass, ${fails} fail`);process.exitCode=fails?1:0;
