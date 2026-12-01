# Front C fixes #160 and #159 (#158 moved to the integration branch)

Branch `claude/v1-ios-swiftui-i158-fixes` from front C `bf7bca80`. Simulator RepMile-C-3.

## #158: not on this branch

Front C at `bf7bca80` does not carry the CCP-ONB-1 contract (`CoachingPresentation/Requests/OnboardingFields.swift`, `knownExercises`,
time goal, coach, `specialPopulationNotStated` exist only on the integration branches). #158 is done on
`claude/v1-ios-integration-i158-onboarding-contract` (from sync C 4), as the orchestrator directed.

## #160: the engine's HOLD is an answer

Replay `scratch/i160-hold-before-week1.mjs` (real CoachingCore through the integration boundary, read-only; output `engine-replay-i160.txt`,
ALL PASS): on the day of onboarding, before week 1 starts, every condition answers `ok: true, status: HOLD` ("Review contract or chronology
failed validation"), nothing recorded, and the record keeps it as an open question (plan view `NEEDS_INPUT`, `question.missingInputs: []`).
From the first day of week 1 the same declarations answer KEEP / CLINICAL_HUMAN_REQUIRED.

- `NotFeeling100ViewModel.outcome`: `HOLD` maps to `.held` when the engine's view is NEEDS_INPUT (after the clinical route and ASK). QRE #165
  P2: a HOLD without a view keeps the clinical hold the app already holds (`.blocked` at its level, never lowered), and without one fails
  closed (`.failed("HOLD")`); unknown statuses still fail closed.
- `NotFeeling100Flow`: `.held` shows the plan state the engine returned with the copy the app already uses for it (Hoje and "Não posso neste
  dia": `state.needsInput.title` / `state.needsInput.body`, "Falta uma resposta sua"). No new copy. Identifier `nf-held`.
- Fixture mode mirrors the engine: `FixtureCoachingWriter(scenario:store:)` answers a "Não estou 100%" with the HOLD captures when the
  scenario's plan day is before week 1 (`first-week`), instead of KEEP.
- Captures `Captures/nf-hold-before-week1{,-chest}.json` (`Tools/capture-engine.mjs` §7, deterministic: two runs `diff -r` equal).

**Safety finding (engine, frozen; for QRE/SSCTR and the Founder):** before week 1 a red flag (chest pain "sim", screen answered) also gets
HOLD with no clinical route and no guidance level (replay: every condition). The app shows the engine's answer as it is ("Falta uma resposta
sua"), never "plano mantido" and never a route the engine did not give. The cause is the review chronology (`asOf` before week 0's
`startDate`, `r6-adaptation.mjs` validation → HOLD); the live composition dates the review with the plan's today. Owner: Core / host (A).

## #159: weeks to the race

Replay `scratch/i159-weeks-to-race.mjs` (output `engine-replay-i159.txt`, ALL PASS over 123 proposed plans, 10 km, 5 km and half marathon,
gaps 7–112 days, every accepted length): the engine accepts only 4/8/12/16 weeks with the race before `weeks × 7` days, puts the race in
week `floor(gap / 7) + 1` (its RACE_WEEK phase) and plans POST_EVENT / NEXT_BLOCK weeks after it. Start 7 Dec, race 5 Jan (29 days): 8 weeks,
race in week 5.

- Note (QRE #165 P3): the 04/08 count is date arithmetic (`gap / 7 + 1`) that the replay shows equal to the engine's RACE_WEEK for every
  case run; it is not re-checked against the engine in CI. 31/33 read the engine's own RACE_WEEK.
- 04 (`835:2245`) and 08 (`835:2475`): "N semanas até lá" / "N semanas até os seus 10 km" and the timeline read `OnboardingViewModel.weeksToRace`
  (`OnboardingDraft.raceWeek`: the week holding the race, from the dates) — 5, not 8. The request still carries `planWeeks` (8): the shortest
  horizon the engine accepts.
- 31 (`837:1144`) and 33: the title reads the engine's RACE_WEEK (`OnboardingPlanPreview.raceWeeks`, 5); no number when the engine planned
  none. The period ends with the race week ("de seg, 7 dez a dom, 10 jan: … e a prova"), never the horizon after the race.
- Scenario `race29-onboarded` and persona `race29` (Debug), captures `Captures/race29-*` (`capture-engine.mjs` §8).

**Open for the Founder:** the contract makes an 8-week plan for a race 29 days away; the engine fills weeks 6–8 with POST_EVENT/NEXT_BLOCK,
which 31 does not name (no Figma copy). Ending the plan at the race needs an engine/contract change (plan length = race week), not a Swift rule.

## Tests and gates (final HEAD in the PR)

- RepMileUI unit tests: see `unit-tests.txt`. New: `HoldAnswerTests` (5), `WeeksToRaceTests` (5); `GuidanceLevelTests` capture count 28.
- XCUITest: `EligibilityRestUITests.testBeforeWeek1TheEnginesHoldIsShownNotAnError`, `OnboardingUITests.testWeeksToTheRaceAreTheRaceWeekNotThePlanLength`.
- `sim.sh all --sim RepMile-C-3`: see `sim-all.txt`. `guard.mjs`, `swift-size.mjs`: see `gates.txt`.
- Screenshots (`screenshots/`, Figma node in the name): 04, 08, 31 (#159) and the held state of "Não estou 100%" (#160, both cases).
