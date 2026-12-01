# SSCTR re-review: CCP-PLAN-2 phase A fixes (PR #166) against the RECHECK conditions

**Record facts**

| Field | Value |
|---|---|
| Date | 2026-12-01 |
| Target | Branch `claude/v1-ios-integration-i151-ccp-plan2`, head `99ed8ad3`: engine `e4b6e3ba` (fix over `fcd8316c`), AMENDMENT-7 `0fc9a044`, SANITIZATION-7 `973c0183`. `CoachingCore/src` is byte-identical between `e4b6e3ba` and `99ed8ad3`. Read-only. |
| Conditions under review | `SSCTR_I151_RECHECK_CCP_PLAN2A.md`: RUNQ c5 and c6, STRDOSE (a) and (b)/D1, S1, P1. Mapped in `CCP-PLAN-2A.md` §8. |
| Reviewer | SSCTR-1.0.0 (constitution SSCTR-CONST-1.0.0), software agent, PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. No human credentials. |
| Validation status | No human, empirical or clinical validation |
| Gates | No gate is closed and nothing is published by this record |

**Independence.** I am a fresh instance. I did not write the conditions, the three I151 records, or the code. I judge implementation fidelity against conditions that were already decided. I do not re-open the science behind them.

**Literature access.** No new material scientific claim is made here, so no literature search was run. WebSearch and WebFetch were available as deferred tools but were not loaded. The evidence status of RUNQ, RUNVOL and STRDOSE is as recorded in `SSCTR_I151_REVIEW.md`, unchanged.

**Working-tree caveat.** The plan2 worktree has uncommitted changes from another session (#161: `r6-adaptation.mjs`, the CoachingHost bundle and pin). To avoid testing those bytes, every result below was produced on a clean `git archive 99ed8ad3` export in the scratchpad.

## What I ran

- **Matrix suite.** `node --test test/v1plan2-quality-matrix.test.mjs` on the clean export: **18/18 pass**, including the six `RECHECK` tests.
- **AMENDMENT-7 verifier.** It needs a git checkout, so I could not run it on the export, and the live worktree is dirty. I relied on the recorded `amendment-7-check.txt` (91/91, exit 0); I did not re-run it independently.
- **My own read-only probes** (synthetic matrix profiles):
  - The structured-run pattern per week for all 18 profiles.
  - The maximum reps of every loadless row.
  - Which profiles carry the easy alternative.
  - A stored R6 plan reviewed under the view, against the same review under R6 (walk/jog parity on the re-plan path).
  - The text of the D1 note.

## Condition → code → evidence → verdict

| Condition | Code | Evidence | Verdict |
|---|---|---|---|
| **RUNQ c6.** Hold the largest step that fits; no toggling. | `qualityFor` walks the ladder down from the due step to the largest one that fits, marked `heldForTime`. Only with the view. | Weekly pattern from the first structured week: SHORT_SESSIONS `..QQQQhhhhhhhhhh` (27 min, step 2 held), GENERAL_CONDITIONING `.....QQQQQQQQQhQ`. No profile toggles. Every session is within the declared minutes. | **CONFIRMED** |
| **RUNQ c5.** Equal easy alternative on GENERAL/REGULAR. | `distributeRun` adds `alternative {role:'EASY'}` with an "equal alternative" explanation. `buildWeek` carries it. | 14/14, 16/16 and 11/11 structured sessions in the GENERAL/REGULAR profiles carry it. PERFORMANCE and RACE carry none, which is correct because c5 was scoped to GENERAL/REGULAR. | **CONFIRMED** |
| **STRDOSE (a).** Loadless accessory capped at the range top. | `advanceStrength` clamps non-MAIN BODYWEIGHT reps to the role's range top (for example 15 for isolation). The row says "the dose holds; a harder level is your choice". | The highest loadless accessory reps in any profile and week is **15** (it was 18–19). The note is present at the top. | **CONFIRMED** |
| **STRDOSE (b) / D1.** One-time disclosure when doses change. | `finishProposal` adds a non-blocking `PLAN_RULES_UPDATED` note on the first view re-plan, sets `ruleView`, and removes the note at the next review. | Shown once, then removed. The current week is unchanged. A plan made under the view gets no note. | **CONFIRMED**, with follow-up F1 |
| **S1.** Safety parity with the view on. | No new code. | The test covers pain, persistent pain, clinical concern, unknown and unconfirmed eligibility, D24 return (ready, not recovered, sign), restart with and without pain, and walk/jog byte for byte. My probe adds the re-plan path: beginner walk/jog after a review is identical under R6 and the view, across 16 weeks and 3 profiles. | **CONFIRMED** |
| **P1.** `ruleView` provenance. | The plan records `ruleView:'CCP-PLAN-2A'`. `viewOptions` reviews it under that view when the caller passes no flag. Used in `evaluateProgram` and `historicalStateOf`. | The P1 test passes. An R6 plan stays R6. | **CONFIRMED**, with residual R1 for Core/QRE |

## Rule 14: science versus experience

1. **Safety and eligibility.** Unchanged and parity-tested; not flexed.
2. **Strong evidence.** No dose left the recorded ranges.
3. **Several valid options.** These were chosen:
   - holding a step rather than trimming it;
   - holding at the range top rather than auto-swapping to a harder variant.
4. **Experience improves.**
   - The structured run no longer comes and goes.
   - Accessory numbers look normal.
   - Changing a stored plan is now explained.
5. **Nothing over-conservative was introduced.**

**Plan stability.** It improves. SHORT_SESSIONS holds a 27-min structured run for 11 weeks. That flat run progression is an acceptable cost of 30-min sessions, and `heldForTime` lets the UI explain it.

## Non-blocking follow-ups

- **F1 (copy accuracy, Product/UX).** The D1 text is generic. A complete beginner is told "main lifts at 3 sets" while their block-1 plan shows 2 sets. A two-run-day athlete (TWO_DAYS_EACH) is promised "a weekly structured run" that `QUALITY_NEEDS_THREE_RUN_DAYS` never schedules. The note should state only what actually changed for that plan. The sporting risk is nil; the cost is trust and explainability.
- **R1 (Core/QRE).** An explicit `planQuality:false` still reviews a `ruleView` plan under R6, because the policy hash is equal and nothing refuses it. The app always passes `true`, so this is acceptable. Core/QRE could refuse or note a view mismatch.
- **Observation.** A bodyweight MAIN row (push-up, glute-bridge in BODYWEIGHT_ONLY) still climbs to 14 reps under the R6 rule (top + 4). This is outside condition (a) and acceptable without load.

## Verdict

**Overall CONFIRMED.**
- SSCTR-I151-RUNQ and SSCTR-I151-STRDOSE: their recheck conditions are met in code and tests at `e4b6e3ba`/`99ed8ad3`.
- SSCTR-I151-RUNVOL stays CONFIRMED.
- No REJECT and no new condition.
- The existing funded-human revalidation queue entries for the three records still apply; no new prescriptive approval is added.

**Re-review triggers.**
- Any change to `r6-program`, `r6-authority` or `r6-adaptation` on the safety paths.
- Merging #161 onto this stack.
- Flipping the engine default.
