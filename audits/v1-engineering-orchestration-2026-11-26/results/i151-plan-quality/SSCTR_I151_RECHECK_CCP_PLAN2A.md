# SSCTR recheck — CCP-PLAN-2 phase A (PR #166) against SSCTR-I151-RUNQ / -RUNVOL / -STRDOSE r1

**Recheck facts**

| Field | Value |
|---|---|
| Date | 2026-12-01 |
| Target | branch `claude/v1-ios-integration-i151-ccp-plan2`, head `fcd8316c` (engine `1ab9c521`, base `6030aee7`). Read-only. |
| Reviewer | SSCTR-1.0.0 software agent, PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY |
| Validation status | No human, empirical or clinical validation |
| Gates | No gate is closed and nothing is published by this record |

**Independence.** This is the same instance that wrote the conditions of the three records. It is independent of the CCP author (Engineering), and it judges implementation fidelity, not its own synthesis. A fresh SSCTR instance would be more independent; Chief decides whether one is needed.

**Read.** I read the following:
- `audits/v1-ios-integration-2026-11-26/results/plan2-exit/CCP-PLAN-2A.md`, `plan-quality-matrix.txt`, `gates.txt` and `stored-plan-review.txt`.
- The `6030aee7..HEAD` diff of `r6-authority.mjs`, `r6-program.mjs`, `boundary/integration.mjs` and `facade/entry.mjs`.
- The tests `v1plan2-quality-matrix.test.mjs` (12) and `v1plan2-profiles.mjs`.

**My own read-only engine probes.** These are synthetic matrix profiles, not part of the suite.
- **Pain/persistent-pain eligibility:** `CLINICAL_HUMAN_REQUIRED` with no program, both with and without `planQuality`.
- **BETTER_RUNNER_NO_RACE week 12:** `dead-bug 2x19`, `standing-calf-raise 2x18`.
- **SHORT_SESSIONS weeks 6–9:** the structured run is present, absent, present, absent.
- **Plan provenance:** a plan made with the view carries no marker of it (`policyHash` equals the R6 one).

## Safety, red flags, clinical limits and eligibility

These are unchanged; this part is not flexible.
- The diff touches no intake, eligibility, red-flag, clinical, return-entry, restart or walk/jog rule.
- With the option off, all 18 digests equal R6 byte for byte (pinned).
- With the option on, the clinical outcome matches R6 in my probe.
- **Kept as before:** re-establishment after more than 28 days (cap 2), RETURN_ENTRY, the event-phase reductions, the single-run ceiling and the long-run share cap.
- **Gap:** the suite has no parity test with the option on for the safety paths. See condition S1.

## Condition → implementation → test

### RUNQ

| # | Condition | Status | Code / test |
|---|---|---|---|
| c1 | Admit GENERAL and REGULAR only under the other gates (class or B0-C01, ≥3 run days, development context, 2 executed easy weeks, one step per dimension) | **Met** | `qualityGoal` in `qualityAllowed`/`qualityGateOpen`; tests at lines 58 and 68 |
| c2 | Frequency | **Met** | Weekly is the Founder's choice, inside the range I recorded |
| Flex | Strides from week 1 for EASY_CURRENT and QUALITY_FAMILIAR | **Met** | `stridesNeeds`. NOVICE maps to EASY_LOW, so this matches "intermediate/experienced". Test at line 58. |
| c3 | Diversification | **Not implemented** | Deferred, so the limit holds; a product gap, not a safety one |
| c4 | Placement | **Met** | Never next to the long run, ≤1 per week; invariant test at line 36 |
| c5 | GENERAL/REGULAR structured run shown with an equal easy alternative | **NOT MET** | The alternative exists only at graduation (`qualityIntroduction`). Skipping already holds rather than regresses. |
| c6 | Fit inside the declared minutes: the step holds | **NOT MET** | `qualityPrescription` trims repetitions to 2, then returns null. In 30-min sessions the run appears and disappears week to week (SHORT_SESSIONS weeks 6–9; GENERAL_CONDITIONING week 15). The ladder should stop at the largest step that fits. |
| c7 | Clinical routing unchanged | **Met** | Probe only; see S1 |
| c8 | Two run days get no structured run | **Met** | `QUALITY_NEEDS_THREE_RUN_DAYS` |

### RUNVOL

| # | Condition | Status | Code / test |
|---|---|---|---|
| c1 | Easy runs stay capped at declared minutes | **Met** | Invariant test at line 36 |
| c2 | GENERAL/REGULAR long-run targets up to 75 | **Met** | Set at 75 (the recorded flex) |
| c3 | Rails unchanged | **Met** | Code not touched |
| c4 | Disclosure when declared minutes cap the long run | **Met** | `LONG_RUN_CAPPED_BY_DECLARED_MINUTES`; test at line 77 |
| c5 | Quality minutes count in the share cap | **Met** | Existing weekly sum |
| Cutback | Market alignment | **Met** | +5 min per step, consolidation week −2 steps |

### STRDOSE

| # | Condition | Status | Code / test |
|---|---|---|---|
| c1 | Role-based doses | **Met in main rows** | Main 3×8–10, STRENGTH 4×4–6, RUNNING_SUPPORT 3×6–10 (max 3), HYPERTROPHY up to 4, secondary 3×10–12, isolation 3×12–15, RIR target ≥2; tests at lines 86 and 99. **Exception:** loadless or bodyweight isolation rows keep adding reps past the range top (2×18, 2×19). Those should hold at 15 or offer a harder variant. |
| c2 | No establishment week; ramp then full default sets at RIR ≥3; lower-body first exposure before a key run gets one set fewer | **Met** | Tests at lines 86 and 118; also fixes the one-week run delay |
| c3 | D01 skip-establishment capture | **Not in phase A** | The fallback is the in-session ramp (safe) |
| c4 | Beginner: practice, 2×12–15 RIR ≥4, 2 sets through block 1, then the default, then +1 per boundary | **Met** | Test at line 107 |
| c5 | Fit to time: drop accessories first, disclose | **Met** | `STRENGTH_TRIMMED_TO_DECLARED_TIME`; test at line 126 |
| c6 | Progression and consolidation unchanged | **Met** | — |
| c7 | Change proposal plus recheck | **This record** | — |

## Flag `planQuality`

The rules are behind a flag: on in the app facade, off by default in the engine. **Scientifically acceptable as a release mechanism**, for three reasons:
- **Coverage.** Every prescribing path of the app boundary passes it: `generateProgram`, `evaluateProgram` and `restartProgram`. The only other engine call, `heartRateProfileReading`, does not prescribe.
- **No mixed views.** A plan and its reviews never mix views in the app.
- **R6 unchanged.** The default-off engine stays R6, which keeps the reviewed historical evidence intact.

**Condition P1.** A plan should record the view it was built under, for example in `authorityRefs`. Today a plan made with the view is indistinguishable from an R6 plan by its fields (equal `policyHash`). This blocks provenance for human revalidation and lets a non-flag caller review a PLAN-2A plan under R6 without noticing. The fix is a Core/QRE call, not a safety block.

**Flipping the engine default** remains an open item, without scientific objection.

## Plan stability and athlete-perceived quality (AGENTS rule 14)

**What improves**
- Week 1 now looks like training: about 42 min at 3×8 plus 3×10–12, instead of 25 min at 2×5–8.
- Strides start in week 1 and structured runs come weekly from week 3.
- The long run visibly grows to 70–75 min with cutback weeks.
- Main lifts reach 4×8 for hypertrophy.
- Each of these sits inside the recorded evidence range (rule-14 classes 3 and 4). The removed establishment week was class 5: conservative without a real risk for people who already train.

**What hurts perceived quality, sporting risk low**
1. **Structured run toggling in short sessions (RUNQ c6).** It reads as random. Hold the largest fitting step instead, for example 2–3×5.
2. **Accessory reps of 16–19 (STRDOSE c1).** They look odd.
3. **Main reps fixed at 8 on paper for 16 weeks** (load progression is not projected). The UI should say "progress = load" so the athlete feels progress. This is a presentation item.

**Stored plans**
- On the first review under the app, a stored R6 plan for an athlete who already trains goes from about 7 to about 15 sets per session, and GENERAL plans gain a weekly structured run once easy weeks are done.
- The reason is sporting and decided (the corrected dose), so a one-time change is acceptable. The review should tell the athlete once why the plan changed (condition D1), so it does not look like replanning without a motive.
- Broader stored-plan stability stays with QRE, as the CCP says.

**Two-run-day athletes.** The long run grows from 60 to 75 while easy stays at 45; the share cap does not apply below 3 runs (R6). Steps stay within the single-run ceiling, so this is acceptable.

## Verdicts

| Record | Verdict | Required before Verified |
|---|---|---|
| SSCTR-I151-RUNVOL | **CONFIRMED** | — |
| SSCTR-I151-STRDOSE | **CONDITIONS** | (a) Cap loadless/bodyweight isolation reps at the range top, holding or offering a harder variant, with a test. (b) D1, the one-time disclosure when a stored plan's doses change at review. (c) S1, below. |
| SSCTR-I151-RUNQ | **CONDITIONS** | (a) c6: the ladder stops at the largest step that fits the declared minutes, so the weekly structured run does not toggle, with a test on SHORT_SESSIONS and GENERAL_CONDITIONING. (b) c5: the GENERAL/REGULAR structured session carries the equal easy alternative (engine field; UI may follow), with a test. (c) S1, below. |

**S1 (both conditional records).** One parity test with the option on: clinical/pain, unknown eligibility (ASK), return entry, restart and walk/jog give the same safety outcomes as R6.

**P1** (view recorded in the plan) is recommended for Core/QRE.

**Not required for phase A:** RUNQ variety (c3) and D01 capture; both are deferred safely. No REJECT.

**Re-review.** On the fix commits, or if any safety-path byte changes.
