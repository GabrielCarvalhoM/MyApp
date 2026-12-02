# i147-i174-day-based — #147 B (Day-Based Training) and #174 A (screen 32), front C

Founder decisions: #147 comment 7328651234 (option B), #174 comment 7328650242 (option A). SSCTR ruling r1 (01/12) on the texts,
`audits/v1-engineering-orchestration-2026-11-26/results/i147-day-based/SSCTR_RULING.md` (branch `claude/v1-engineering-orchestration`); SSCTR
accepted "" turns as the interim state until the D2 amendment, on condition that the shift negotiations never reach a screen.

## What changed in the app

| Screen (Figma `90oyvXHxxBQAvr1netov7S`) | Before | Now |
|---|---|---|
| 09 Sua semana `862:2271` | Manhã/Tarde/Noite chips per sport (required); "Quinta: força de manhã, corrida à noite"; disabled "Ajustar um dia" | No chip, no substitute question; Continuar opens with the days; "Quinta tem corrida e força. A ordem e a hora ficam com você."; "Corrida em cima e força embaixo é só a forma de mostrar." |
| 16 `836:882` | "Quinta com os dois, em turnos diferentes." | "Quinta com os dois; a hora e a ordem são suas." |
| 30 `837:1059` | "Coordenando os dois · Quinta: força de manhã, corrida à noite" | "Quinta: corrida e força no mesmo dia" |
| 32 `837:1323` / `1791:10754` | Alpha sheet: Apple/Google/e-mail disabled, "Indisponível nesta versão", "Já tenho conta · indisponível nesta versão" | "Seu plano fica neste iPhone", canonical body, one CTA "Continuar neste iPhone", the legal line |
| 34 `837:1239` | "Mudar dias ou horários" | "Mudar dias" |
| Hoje `572:203`, `508:69` | double day: "Próxima" + "Previsto" | both "Hoje" until done; done stays "Feito" |
| Request | `runTurn`/`strengthTurn` "PM"/"AM" from the chips | "" (`OnboardingDraft.noShift`): the engine reads it as unknown, the same as an absent field |

Already absent from the app before this increment (Figma-only, nothing to remove in code): "Por que nessa ordem?", "Ordem do dia" sheet,
interval arcs (35h/12h), "1º/2º", "Próxima · noite", order phrases of the session detail. The T1/T2/T4/15b tips need engine signals D1/D2
that do not exist: not shown, nothing inferred in the UI.

## Engine evidence (real CoachingCore, read-only)

- `scratch/i147-turnless-replay.mjs` → `engine-replay.txt` (ALL PASS): Lucas as the app sends him with PM/AM, "" and absent turns; two
  sports with a shared Thursday, run only, strength only (refused for the D05 long-run day in every variant, not for the turn); replanning
  (UNAVAILABLE_DAY on the double day: MODIFY / RESCHEDULE_WITHIN_WEEK) and restart with "" turns. "" == absent; no session carries a shift;
  no answer the app reads (onboard, plan, sessions, presentation, status) carries SHARED_DAY_TURN_UNKNOWN, BACK_TO_BACK_CONFIRMATION,
  `negotiation` or `backToBackOrder`.
- `scratch/i147-turn-plan-diff.mjs` → `turn-plan-diff.txt`: with "" instead of PM/AM, LOWER and UPPER swap Monday/Wednesday in weeks 2–8
  (Lower on the eve of the double day). Week 1 identical. Accepted by SSCTR as interim until D2.

- `race29` captures (regenerated from the golden with "" turns; for the D2 dossier, QRE #188 P3-4): in the week of 28 Dec (the week
  before the 10 km of Tue 5 Jan) Monday becomes UPPER (34 min, 3 sets per main lift) and the lower session moves to Wednesday 30 Dec as
  MAINTENANCE (13 min, goblet squat 1 + DB RDL 1); with PM/AM it was LOWER on Monday (goblet squat 3, DB RDL 3, split squat 2, calf raise
  2) and an UPPER MAINTENANCE on Wednesday. The week's lower-body dose drops (from 10 lower sets to 2) and the lower work sits closer
  to the race. Engine outcome, not a UI rule; it goes to the D2 dossier with the LOWER/UPPER swap above.

## QRE #188 round 1 (CHANGES_NEEDED) — fixes

- P2-1 Plano: on a day with two or more sessions still to do, none is "Próxima" (`PlanWeekSummary`); once one is done, the one left is
  (`509:115`).
- P2-1 Hoje, provisional decision of the coordinator (a Founder Decision will be opened with a Figma exploration): the structure of
  `572:203` (one card highlighted with ▶ and halo, one start), but the highlight, the start and "Ver o treino" follow the athlete's pick:
  tapping the other card of today moves them to it; without a tap they sit on the card drawn on top (a display position, never an engine
  criterion). Both cards keep "Hoje"; no text speaks of an order; after one is done the highlight goes to the one left.
  Canonical `572:203` itself highlights the strength card ("Hoje · Corpo inteiro · proxima", CTA "Começar corpo inteiro").
- P3-1: `Captures/double-day-onboard` (the onboard answer with "" turns) decodes as a plan created with no question, no pending
  change, nothing missing; the static scan also covers `CoachingPresentation/Sources`.
- P3-5: the done card reads "Feito" (the canonical says "Feita · 7h00"): kept as is, noted.

## Gates (HEAD below)

Code HEAD `bb59326d` (branch `claude/v1-ios-swiftui-i147-i174`), simulator RepMile-C-2 (iPhone 18 Pro, iOS 27.2), 01/12:
- RepMileUI unit tests (`xcodebuild test -scheme RepMileUI`): **364/364** passed (`unit-tests.txt`; new: DayBasedTrainingTests 7,
  LocalPlanSheetTests 3).
- `sim.sh all --sim RepMile-C-2`: build + launch + tests, **124/124** passed, 0 skipped (`sim-manifest.json` commit bb59326d,
  `test-summary.json`, `ui-tests.txt`); includes DayBasedUITests 4 (09 without chips, 16, 32 with only the CTA, Hoje/Plano/session on
  the double day, after the strength).
- `guard.mjs`: 1725 caminhos alterados · 1725 OK · 0 exigem aprovação · 0 proibidos.
- `swift-size.mjs`: 201 arquivos Swift em HEAD · limite 350 · 0 acima do limite fora do baseline.
- Screenshots (`screenshots/`, `captures.sh RepMile-C-2`, DayBasedUITests in light and dark, half resolution, `SHA256SUMS`), Figma node
  in the name: 862-2271 (09), 836-882 (16), 837-1323 (32), 572-203 (Hoje dia duplo), 508-69 (Hoje, força feita), 509-115 (Plano),
  643-45 (Treino planejado).

Fidelity against the canonical nodes (read with the Figma MCP, file `90oyvXHxxBQAvr1netov7S`): 09 texts, chips hidden in `1793:4566`/
`1793:4602`, "Leitura" card (radius 22, icon 18) and the representation line match `862:2271`; 32 title/body/CTA/legal line match
`1791:10754` word for word; Hoje cards both "HOJE" as `572:203`. Out of scope, noted: the done card reads "Feito" without the time
("FEITA · 7H00" in `508:69`; `observedAt` exists in the record); Plano tags the run "Próxima" before either session of the double day is
done (`509:115` shows it only after the strength); 34 "Mudar dias" stays held (disabled), as before.

## Storage (#174: "se você apagar o app, o plano e os registros vão junto")

Read in the composed app (`origin/claude/v1-ios-integration`):
- Plan record and side files (CoachingHost): `Application Support/CoachingHost`, `isExcludedFromBackup = true`. Run recordings
  (RunRecorder) and the onboarding draft (OnboardingStore): Application Support, excluded from the backup. The athlete identity file: same.
  All go with the app.
- Keychain (service `fit.vilumo.repmile.lab.coachinghost`): only the record's integrity key and anchor `{version, docMac, carriedSeq}`,
  `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` (never synced to iCloud Keychain, never restored to another device). They survive a
  deletion (iOS keeps Keychain items) but hold no plan and no log; the next install's first launch removes them (`FirstLaunch.reconcile`,
  FRESH_INSTALL_PURGED).
- No iCloud: the entitlements carry HealthKit only (no CloudKit, no ubiquity container, no key-value store); no backend.
- HealthKit is read-only (`requestAuthorization(toShare: [])`): the app writes nothing to Health.
- Caveat: `Application Support/HealthKitIngest/queue.json` (front B) is NOT excluded from the device backup. It holds the history summaries
  read from HealthKit, the user-entered runs and the delivery ledger. Deleting the app deletes it from the iPhone, but an iCloud/Finder device
  backup made before may hold a copy, which a full device restore would bring back (without the plan). The text stays true for the app
  ("não guardamos cópia na nuvem"); the exclusion is a front B follow-up, consistent with QRE-A-11.
