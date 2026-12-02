# SSCTR record — #179 starting point, #180 distance + pace, #153 session variety (r1, 2026-12-01)

**Record facts**

| Field | Value |
|---|---|
| Reviewer | SSCTR-1.0.0 software agent, PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY |
| Validation status | No human, empirical or clinical validation |
| Gates | No gate is closed and nothing is published by this record |
| Founder input | Decided by the Founder (rules 14 and the 01/12 addendum), so this record rules **how**, not **whether**. Every flex is marked **FLEXED FOR EXPERIENCE**. |
| Not flexed | Safety fail-closed, red flags and urgent signs, CLINICAL_HUMAN_REQUIRED, eligibility and injury gates |
| Approval effect | Prescriptive approvals here create funded-human queue entries for Chief to append (ids `HQ-I179`, `HQ-I180`, `HQ-I153`). Each needs a CCP with an independent SSCTR recheck before Verified. |

**Inputs**
- Issues #179, #180 and #153 (latest comment), read as data.
- A read-only replay of the preview facade (`~/.codex/worktrees/myapp-v1-preview/MyApp`, HEAD `56032724`, `ios/Packages/CoachingHost/facade/entry.mjs`).
  - **Athlete:** synthetic, GENERAL run goal, run days 3 at 45/80 min.
  - **Anchor:** `RACE_RESULT` 10K in 4210 s (7:01/km), 2026-11-22, GPS, RPE 8, tolerated, normal conditions.
- **Already-reviewed sources read, not re-reviewed:**
  - `CoachingCore/v1/RUN_CALIBRATION_EXTENSION_V1.json` (RC, SSCTR-V1RC-DECISION-r1).
  - `CoachingCore/v1/RUN_FORMATS_V1.json` (RWS, SSCTR RWS R2/R3/R3A).
  - `src/r6-intake.mjs`, `v1-run-calibration.mjs` and `OnboardingDraft+Intake.swift`.
- **Literature** is from this session's #151 snapshot: Frandsen 2025 and Ramskov 2018 (full text); Oliveira 2024 (full text); Milanović 2015 (abstract only). I ran no new search on time-trial safety, so that claim is limited (see #153).

## #179 — the recent result should set the starting point

### Engine facts (replay)

1. **The anchor reaches the engine, but only the calibration uses it.**
   - Calibration is `CALIBRATED` from the intake `RACE_RESULT`: 10K-equivalent 4210 s, margin 0.05 (`MEASUREMENT_GPS` plus `SLOW_RUNNER_MARGIN`), valid until 2027-01-17. All four RC boundaries are on.
   - The easy band is 525–650 s/km (8:45–10:50), long 535–665.
   - The Founder saw 8:35–10:25. My inference is an OFFICIAL or non-GPS measurement (smaller margin).
2. **The anchor changes neither class nor volume, by design.** `r6-intake.mjs:169-170` reads a race only when the longest recent run is unknown, only for the long run, and "never a fitness estimate or a pace".
   - It also requires `sport:'RUN'` and `completed:true`, which the Swift `PerformanceAnchor` never sends. So even that path is dead from the app.
3. **The small start comes from missing weekly minutes, not from the anchor.**
   - With weekly minutes unknown, the class is `EASY_UNKNOWN`. Week 1 is three 20-min runs (5 warm + 10 steady + 5 cool, expression `TIME:EASY`) with a distance *estimate*, which matches the "2.4 km".
   - With 150 min over 3 days declared, the same athlete gets `EASY_CURRENT` at 45/45/60.
   - Most likely cause: #158 (the new onboarding doesn't send the CCP-ONB-1 fields). This needs confirming on the Founder's real intake; Engineering can read it.

### Verdict: APPROVE_WITH_CONDITIONS

**Minimal change, in order**

**A. App only (no science).** Close #158 so recent days, minutes and longest run reach the intake. Map the anchor with `sport:'RUN'` and `completed:true` when `tolerated` and the kind is RACE_RESULT, TIME_TRIAL or FIELD_TEST.

**B. Engine rule (CCP).** A *valid recent anchor* counts as current single-session exposure.

**Valid anchor** — all of the following:
- RC evidence kind, 3–42.2 km and at least 10 min.
- Dated 28 days or less before intake, completed and tolerated.
- No stop for a symptom.
- No break of 14 days or more since it.
- Eligibility currently NONCLINICAL_CONFIRMED.

A pain, symptom-stop or clinical answer keeps its route: CLINICAL or ASK, never a dose.

**Effects**
1. **Ceiling.** It sets the single-run-ceiling reference to the race duration. The existing +5 min rule then applies (Frandsen 2025: injury association with single sessions above the 30-day longest run).
2. **Weekly minutes unknown.** Instead of the 15–20 min entry, the class becomes EASY_CURRENT-equivalent with:
   - week-1 easy runs at the lower of declared minutes and 50% of race minutes (rounded to 5, between 20 and 45);
   - a long run at the lower of declared long-run minutes and race minutes minus 10.
   - For the replay athlete that is about 35/35/60.
3. **Weekly minutes declared.** The class comes from them as today. The anchor can only raise the ceiling, never lower anything.
4. **Unchanged.** Strides from week 1 (STRDOSE/RUNQ flex), structured runs only after 2 executed easy weeks, every other gate.

**FLEXED FOR EXPERIENCE:** a single recent race counts as exposure for session length, instead of R6-COLD-START's 15–20 min entry whenever weekly exposure is unknown. The evidence range still holds because the injury association is with single-session spikes relative to the longest recent run, which the race defines. The week-to-week ratio showed no association.

**Not changed:** a race never sets frequency (one race is not a weekly habit), never sets quality, and never sets pace from a goal time.

**C. Easy band presentation.**
- **Not flexed:** the fast edge stays a ceiling ("not faster than X").
- **FLEXED FOR EXPERIENCE:** the slow edge is shown as "slower is fine" rather than a target range that reads as walking. Running slower than easy carries no risk. Any change to RC `slowFraction` or the margins needs its own RC record; I do not change them here.
- A 20-min easy run should not be split 5+10+5 with warm-up and cool-down. That is a presentation item.

## #180 — distance and pace targets; easy = distance + effort

**Engine fact.** RWS (already reviewed) already prescribes runs natively by distance, with pace from RC bands, rotation patterns and suppressions. Week 1 was TIME because establishment and first exposure are suppressed and continuous easy distance needs an observed continuous pace.

### Verdict: APPROVE_WITH_CONDITIONS

The minimal change is the default expression plus one easy-run allowance; there is no new contract (RWS and RC exist).

**Conditions**
1. **Quality sessions.** Distance plus a pace target from the RC band of the domain, only while calibration is `CALIBRATED`/current (RC ≤56 days, RC margins). Duration is estimated from the band.
   - **Not flexed:** `effortGoverns` stays. If the pace feels harder than the cue, slow down.
   - Pace never comes from a goal time, and harder paces are never derived from easy pace (standing rules).
2. **Easy and long runs.** Distance plus effort; pace is shown only as the ceiling.
   - **Distance** = planned minutes × central band speed, rounded *down* to 0.5 km.
   - **Check:** the run, at the slow edge, must still fit the declared minutes and the single-run ceiling; otherwise round down further.
   - **FLEXED FOR EXPERIENCE:** with a valid recent anchor (#179 B), easy and long runs may be distance-based from week 1, instead of waiting for observed continuous pace. The evidence range still holds because the slow-edge check keeps the time dose and the ceiling.
3. **No valid anchor.** No pace targets. Quality by time plus effort; easy by time plus effort until RWS observes continuous pace (existing suppression); then distance plus effort. The calibration path is the #153 time trial or a declared result.
4. **Conditions and surfaces.**
   - Heat, hills, trail, strong wind and treadmill: pace is neutral and effort governs.
   - Walk/jog, restart, return and race day stay time-only.
   - Bands change only at week boundaries, and recalibration follows RC.

## #153 — session catalogue and rotation

All types are presentations of reviewed intensity domains and doses unless marked otherwise.

**Session types**
- **Easy and long:** existing. One easy run per week may be PROGRESSIVE_EASY (RWS) or shorter, so easy weeks also vary.
- **Strides:** existing.
- **Tempo / cruise / progression / half easy + half tempo / alternating-pace km:** THRESHOLD_CONTROLLED (or HM effort for alternating km). The harder minutes equal the current threshold ladder step total (15→30 min); recoveries per the ladder. Already approved as presentations in RUNQ.
- **Intervals 400–1000 m and blocks:** TEN_K_EFFORT at the reviewed dose (5–6 × 3–4 min, total 12–24 min). Expressed in metres through RWS patterns (EVEN_REPEATS, DISTANCE_RECOVERY, MIXED, PYRAMID), sized from the athlete's band; for a 7:00/km runner that is about 400–600 m reps.
- **Fartlek:** time-based surges at the current step dose and cue (approved in RUNQ).
- **Short 5K-effort reps (2–3 min): LIMITED_REVERSIBLE_RECOMMENDATION.** Evidence is supportive (HIIT is effective: Milanović 2015, abstract only), but I have reviewed no dose for this engine.
  - **Entry:** 5 × 2 min at FIVE_K_EFFORT, recovery at least equal; at most 15 min total work.
  - **Who:** only EASY_CURRENT after 4 or more executed quality sessions without adverse response, or QUALITY_FAMILIAR.
  - **Finalising:** needs a bounded RC/RWS dose record.
- **Time trial (contra-relógio): LIMITED_REVERSIBLE_RECOMMENDATION.** It is a maximal effort, and I ran no search on its safety in this population.
  - **When:** not before week 4. Only for EASY_CURRENT or QUALITY_FAMILIAR after 2 or more executed quality sessions without adverse response.
  - **Gates:** current nonclinical eligibility plus the RWS warning-sign screen.
  - **Dose:** 3–5 km, or 20–30 min, after a warm-up of 10 min or more. It replaces that week's quality, is never next to the long run, and comes at most once per 8 weeks (a consolidation week of every second block).
  - **Never in:** TAPER, RACE_WEEK, POST_EVENT, WALK_JOG, RESTART, RETURN, EASY_LOW or NOVICE.
  - **Stops:** a stop for a symptom routes clinically.
  - **Use:** it feeds RC as TIME_TRIAL evidence, and the athlete may swap it for tempo.
- **Hills:** only with declared terrain and a separate dose review (unchanged).

**Doses by level**
- **Beginner graduate (B0-C01) and the first 4 quality sessions:** threshold family only (RWS novice entry EVEN_REPEATS). No 10K/5K reps and no time trial.
- **Intermediate (EASY_CURRENT):** threshold ladder; 10K-effort intervals after 2 executed threshold sessions (existing rule); 5K reps and time trial as above.
- **Experienced (QUALITY_FAMILIAR):** start from the familiar step; all types.
- Each family keeps its own ladder step. Switching family never raises hard-work minutes above the previous week's quality plus one step.

**Rotation**

| Goal | Rule |
|---|---|
| GENERAL / REGULAR / PERFORMANCE | One quality session every week (Founder decision). In each 4-week block: threshold family → 10K-effort intervals → fartlek or alternating km; the consolidation week takes the consolidation dose of a threshold presentation, or the time trial every second block. The same type never appears in consecutive weeks, and the pattern or presentation rotates within a type. |
| RACE | BUILD: threshold 2 of 3 development weeks, intervals 1 of 3. SPECIFIC: event-specific 2 of 3 weeks (10K effort for 10K, HM-specific for the half), threshold 1 of 3. TAPER and RACE_WEEK unchanged. |
| ≥4 run days | Still one quality session per week (R6 ceiling); a second is not approved. |

**Minimal engine change**
- A quality-family selector with the rotation above (a rule in `r6-program.mjs`; CCP).
- RWS pattern rotation turned on for these families.
- The two LIMITED doses only after their dose record.

Engineering should check why the Founder saw identical weeks 3–12 when RWS already has rotation entries: suppression, FIRST_EXPOSURE, or a TIME expression preference.

**Evidence status**
- Rotation of approved doses: SUPPORTED_WITH_LIMITS. Intensity-distribution trials all include varied above-threshold work (Oliveira 2024), and intensity progression showed no injury excess (Ramskov 2018, wide CI).
- Retention value of variety: Founder DECIDED, not a scientific claim.
- 5K reps and time trial: PLAUSIBLE_BUT_UNCERTAIN, hence LIMITED.

**Confidence:** #179 MODERATE, #180 MODERATE (built on reviewed RC/RWS), #153 LOW–MODERATE.

**Re-review:** on the CCP diffs, an RC/RWS change, any adverse signal, or by 2027-06-01.
