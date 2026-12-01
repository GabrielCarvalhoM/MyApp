# #158: the new onboarding sends the CCP-ONB-1 fields (and never holds a clinical sign)

Branch `claude/v1-ios-integration-i158-onboarding-contract` from sync C 4 (`d20c169f`). Simulator RepMile-C-3.

## What changed

- `OnboardingDraft+Intake.swift` (new): the answers as the CCP-ONB-1 contract carries them, only what a screen of the flow asked.
  - 02 "Só força" / "Só corrida": the other sport's fields are omitted (`runDays: []`, no minutes, no long run, no turn, no months, no
    recent facts; `goals.run.kind` / `goals.strength` NONE; `equipment: []` for "Só corrida").
  - 03 without a race: `goals.run.kind` is the aim's engine word and no `weeks` (the engine's own 12).
  - 05: `event.timeGoalMinutes` (min + s/60); "Seguir sem meta" sends nothing.
  - 21b "Já corri e parei" with 1–3 days: `recent.runDaysPerWeek` only (minutes and longest run unknown: omitted, never zero).
  - 24 "Condições": "Normais" → `conditions: []`; "Calor ou subida" is not encoded (one item for two engine codes, CCP-ONB-1 §D20).
  - 27: "Nenhum destes" → `specialPopulation: []`; an item marked → `specialPopulationNotStated` (`.notAnswered`, or
    `.pregnancyOrPostpartumUnspecified` for the combined item): the key is omitted, never "none".
- `OnboardingDraft.build`: **safety (CCP-ONB-1 §X.1)** — the hold is the contract's own (`OnboardingAnswers.hold`), checked after the
  request is built: a clinical sign marked on 27 always reaches the engine, with a single sport, without a race, beside the combined
  gestação/parto item, or even with another answer missing. Only the combined item without a sign stays held (D02, #110/#123).
- `BuildHold`: D05, D03, D12 lifted (CCP-ONB-1 carries them); D02 remains.

## Not sent, and why (no screen asks them in the flow)

- 07 Prioridade (`schedule.temporaryPreference`), 15 Treinador (`athlete.coaching`), 26 Cargas conhecidas (`athlete.knownExercises`) and the
  shared-day question `838:4011` (`schedule.sameTurnConfirmed`) are held out of the #101 flow (engineering decision 27/11). Rule 6: no
  screen is added here; bringing them back is UI work on the approved Figma frames.
- Known exercises: the contract's `KnownExercise` carries id, sets, reps, RIR and load {value, unit, convention} only. `familiar`,
  `current`, `tolerated` and `observedAt` (which the engine needs to prescribe the known dose) are in no contract version (checked on every
  remote branch) and no approved screen asks them (CCP-ONB-1 §D01): an amendment and a Founder/SSCTR decision come first.

## Engine replay

`scratch/i158-onboarding-fields.mjs` → `engine-replay.txt` (real CoachingCore through `api.onboard`, read-only, ALL PASS): Lucas with the
time goal (goal read back INSIDE_RANGE), "Só força" (running not programmed, 12 weeks), "Só corrida", no race (REGULAR, 12 weeks), "Já corri
e parei" with 2 days, and the #158 repro "Só força" + "Dor hoje", no race + pain, and the combined item + pain: all three
CLINICAL_HUMAN_REQUIRED, not enrolled.

## Tests

- Unit: `OnboardingIntakeFieldsTests` (8, new), the golden of Lucas (now with `timeGoalMinutes` and `conditions`), the hold and return
  tests rewritten for the lifted holds, `testAMarkedSignAlwaysReachesTheEngine`.
- XCUITest: `OnboardingUITests.testAClinicalSignOnASingleSportReachesTheEngine` (new), `testAHeldPersonaCannotBuild` (D02 held, Rafa builds).

## Live journey (rule 12)

`LiveCompositionTests.testAClinicalSignOnASingleSportReachesTheRealEngine` (driver `enrollStrengthOnlyWithPain` in
`LiveOnboardingDriver.swift`): a fresh isolated install, no `-scenario`, the real CoachingHost and engine. "Só força", every screen of
that flow tapped, "Dor hoje" marked on 27 and confirmed on 27b, "Montar meu plano" enabled on 29 and sent: the real engine answers
"Retido por segurança" (`838:3689`), no plan and no tab bar; after a relaunch the same state, never the form or a plan. Screenshots of each
step: `screenshots/live-*`.

## Audit #163 (onboarding items)

- I9, 34 (`837:1239`): "Mudar dias ou horários" (an inert, dimmed link) is not drawn; its flow does not exist.
- P21, 04 (`835:2245`): the wheel's "—" row (unanswered, D17) shows only while nothing is chosen; once a date is chosen the row above it is
  blank, as drawn.
- P21, 10 (`836:390`): the dot over the long-run day, and the empty strength slots for an athlete who also lifts, as drawn.
- XCUITest `OnboardingUITests.testTheDateWheelAndTheLongRunDayAsDrawn`; 34 checked in `testLucasBuildsThePlanAndReachesToday`.

## QRE #169 fixes

- P1: `OnboardingViewModel.buildable` and `submit` no longer let a stale race day hold a clinical sign. The guard is
  `draft.eligibility.statesAClinicalFlag || !raceDateProblem`. Test `OnboardingReturnTests.testAClinicalSignIsNotHeldByAStaleRaceDate`: a
  resumed draft with "Dor hoje" and a race two days after the start calls `onboard` once and ends `.heldForSafety`. Without a sign, the
  stale date still holds.
- P3, recorded for CCP-ONB-1: four keys the contract REQUIRES have no "unanswered" form. These are `goals.run.kind` and `goals.strength`
  (strings), and `equipment` and `performanceAnchors` (arrays). Only on the clinical-only path, where a sign is sent before the flow is
  complete, an unanswered one goes as NONE or `[]`. The engine screens the sign first and enrols nothing (replay case "clinical, aims
  unanswered": CLINICAL_HUMAN_REQUIRED, not enrolled). Every optional field left unanswered is omitted.
- Screen 10's dot is checked on the capture only. It is decoration hidden from VoiceOver, because the pill names the day. Screen 04's
  "no — row" is asserted.
- `test-tree.json` from the `sim.sh all` run is kept here. It lists every passed test, the live journey included.
