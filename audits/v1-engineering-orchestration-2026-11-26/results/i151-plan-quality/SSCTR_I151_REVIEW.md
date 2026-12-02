# SSCTR review — RepMile #151 plan quality (r1, 2026-12-01)

Structured records: [`SSCTR_I151_RECORDS.json`](SSCTR_I151_RECORDS.json) (5 records, schema 1.0.0). Proposed funded-human queue entries: [`SSCTR_I151_QUEUE_PROPOSED.json`](SSCTR_I151_QUEUE_PROPOSED.json). Chief appends them to the central queue; this file is not the central queue. Validator `validate_records.py --queue` returned `passed: true`. That checks record consistency only, not scientific truth.

**Reviewer.** Software agent SSCTR-1.0.0, a PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. Chief launched it as a subagent with the constitution and skill loaded. The native adapter type was not separately confirmed, so this is an explicit default-instance fallback. There are no human credentials, no human, empirical or clinical validation, and no gate closure or publication.

**Literature access.** WebSearch was used for discovery. PubMed and PMC pages returned a captcha to WebFetch, so records and open-access full texts came from the Europe PMC REST API. Full text was read (relevant sections) for these sources: Frandsen 2025, Ramskov 2018 (Run Clever), Oliveira 2024, Currier 2023, Schumann 2022, de Carvalho e Silva 2022 and Blagrove 2018. Only the abstract was read for: Muñoz 2014, Milanović 2015, Ramos-Campo 2024, Grgic 2018, Schoenfeld 2017, Androulakis-Korakakis 2020, Bosquet 2013 and Dideriksen 2016. A Doma 2017 acute review was not located, and Llanos-Lagos 2024 was not read.

**Inputs and their status.**
- **Founder report (REAL).** Relayed by Chief and not verified by me.
- **Engine probe (SYNTHETIC).** Run by Chief at `a507102e`. Engine facts (OBSERVED) are cited by file and line in each record.
- **Founder direction and Founder clarification (chat, 01/12).** Both relayed by Chief. They are DECIDED product inputs, not scientific claims. They turned the question from "whether" into "how, safely", and they allow flexes toward leading consumer apps when a choice stays inside the evidence range. Every flex is labelled `FLEXED FOR EXPERIENCE` in the conditions. Safety fail-closed, red flags, CLINICAL_HUMAN_REQUIRED and injury and eligibility gates are not flexed.

## Rulings (all APPROVE_WITH_CONDITIONS, MODIFY_CANDIDATE, implemented through a CCP with an independent SSCTR recheck before Verified)

| # | Record | Change level | Core of the safe implementation |
|---|---|---|---|
| 1 | SSCTR-I151-RUNQ | Rule change (`qualityAllowed` goal gate) plus a new frequency parameter | **Admit GENERAL and REGULAR.** Every other R6 quality gate stays unchanged: class EASY_CURRENT or QUALITY_FAMILIAR, ≥3 run days, 2 executed easy weeks before threshold or interval work, at most 1 per week, never next to the long run, effort cues only.<br>**Frequency.** Non-race default is every second development week; weekly is an opt-in (flex).<br>**Strides.** Allowed from week 1 for established runners (flex).<br>**Variety.** Threshold ladder, then the reviewed 3–4 min intervals. Progression-run and fartlek are presentations of the same reviewed dose (flex).<br>**Not yet allowed.** Hills and sub-2-minute reps wait for a dose review. |
| 2 | SSCTR-I151-RUNVOL | Parameter | Easy runs stay capped at the declared session minutes (athlete agency). The GENERAL and REGULAR long-run targets may rise up to 75 min. The single-run ceiling, the 0.45 share cap and one step per week are not flexed. The plan tells the athlete when declared minutes cap the volume. |
| 3 | SSCTR-I151-STRDOSE | Parameter plus rule | **Default doses for non-novices, by exercise role.** Main compound 3×8–10 (4×8 allowed for hypertrophy). STRENGTH-goal main 4×4–6. RUNNING_SUPPORT main 3×6–10. Secondary compound 3×10–12. Isolation 3×12–15. RIR 1–3, never to failure by default, maximum 4 sets.<br>**People who already train.** No establishment week. The load is set by an in-session ramp, then the full default sets are done at RIR ≥3 (flex). Exception: a lower-body first exposure the day before a key run uses one set fewer.<br>**D01 (skip establishment).** Requires a catalogue exercise done within 28 days, without pain, with load, unit, sets, reps and RIR. Ordinal RIR answers map to the lower bound.<br>**Time.** Short sessions only when declared time can't fit the default dose (drop accessories first) or for complete beginners. Beginners reach the default sets by the end of the first block (flex). |
| 4 | SSCTR-I151-SPLIT | Catalogue data plus a template-selection rule | **Families.** Chosen by day count. The 3-day default is full body A/B/C, runners included (flex, aligned with #156); upper/lower/full and PPL are options and are suggested when two key runs follow strength days. Any family is available by athlete choice.<br>**Guards.** Weekly volume per pattern is equivalent across families. Every session carries a lower-body demand class. The arranger keeps heavy or moderate lower sessions off the day before a quality or long run, keeps 48 h between heavy lower sessions, and discloses any remaining cost. The PPL legs day never falls the day before a key run.<br>**Catalogue.** New exercises enter only with full B0 fields and B0-C03 admission. |
| 5 | SSCTR-I151-HK | App input plus regeneration; no engine rule change | **Window and data.** Running workouts from the last 28 days.<br>**Completeness.** Defaults to PARTIAL (lower bound only). FULL only when the athlete confirms every run in the window was recorded.<br>**Disagreement.** Use the lower of the two values. If the watch shows more than self-report, ask the athlete to confirm; never raise it automatically.<br>**Uses.** The longest recorded run feeds the single-run ceiling. HealthKit never creates KNOWN_LOAD and never infers effort or eligibility.<br>**Regeneration.** At intake or on an explicit athlete action, prospective only, keeping completed history.<br>**Out of my scope.** Privacy, consent and contract belong to Data, Privacy and Legal. |

## #156 market research — checklist answers (folded into the records)

Market practice from #156 is input, not evidence. Each adoption is labelled FLEXED FOR EXPERIENCE in the records.

1. **Doses 3×8–12 / 4×5–6 / 3×12–15 and ≥10 sets per week.** These are now role-based defaults within the evidence range (Currier 2023).
   - The ≥10 sets per muscle per week figure is the hypertrophy-goal target. It is not required for general or running-support goals.
   - I set no weekly lower-body set cap for runners, because no number is supported. Placement rules and response gating carry that risk.
   - I did not verify the ACSM 2026 umbrella review cited by #156.
2. **Week 1, people who already train.** Normal set count with conservative load. The load comes from the in-session ramp, then the full default sets at RIR ≥3. This matches the market.
   - **Exception:** a lower-body first exposure the day before a key run uses one set fewer.
   - **Absolute beginners:** after technique practice, 2 sets of 12–15 with a light load at RIR ≥4, reaching the default set count by the end of the first block. I did not adopt the market's full set count for beginners in week 1, because untrained people get the most first-exposure soreness.
3. **Structured runs on non-race goals.** Market non-race plans have one structured run every week. A weekly default for GENERAL/REGULAR is also inside the evidence range; choosing it over every second week is the Founder's call. I do not approve a second full quality session per week here, because the R6 ceiling is one; it could go to a bounded review for QUALITY_FAMILIAR runners with ≥4 run days. The long run (+5 min ≈ +1 km per executed week, consolidation every 4th week at −2 steps) already matches the market, so no change is needed.
4. **Interference.** On a day with both a key run and lower-body strength, run first, with the lift at least 6 h later when the athlete's shifts allow. No heavy lower session on the long-run day or the day before a quality session.
   - The existing 30/48/72 h gaps stay; I invented no new minimum window.
   - No sex-specific rule: I did not verify the 2024 meta-analysis on sex differences, so it is a re-review trigger only.
5. **Deload.** Keep the engine's consolidation week every 4th development week (one set fewer, load held). Hevy's −40% load deload is a market reference, not evidence, and I did not review deload evidence in depth.
6. **3-day split.** The default changes to full body A/B/C. The table by day count follows #156: 2 = full A/B, 3 = A/B/C, 4 = upper/lower ×2, 5 = upper/lower + PPL, 6 = PPL ×2. Double progression already exists as REPS_THEN_LOAD. Fitting exercise count to time matches STRDOSE's fill-to-time order.

## Engine facts vs inference

- **OBSERVED (engine).** The R6-RUN-QUALITY envelope does not restrict by goal. The RACE/PERFORMANCE gate is a composition rule (`r6-program.mjs:124-125`).
- **OBSERVED (engine).** The flat GENERAL volume has two causes. Easy runs already equal the declared 45 min. The long-run target of 50 min is below the current longest run of 60, and the engine never shortens a long run.
- **OBSERVED (engine).** FAMILIAR_UNKNOWN_LOAD triggers an ESTABLISHMENT week that also delays run strides and quality by one week (`r6-program.mjs:75`, line 313).
- **INFERRED.** With strength and run days alternating, LOWER/UPPER/FULL_B can protect only one key run. In RACE builds the deadlift FULL_B session falls the day before the long run.
- **INFERRED.** With a 45 min easy cap and the 0.45 long-run share cap, the long run cannot go much past ~70–73 min in this case.
- **Operational choices, not evidence-derived numbers.** The non-race quality frequency, the first-exposure set choice, the 75 min long-run ceiling and the 28-day currency window.

**Confidence.** RUNQ is LOW; the others are MODERATE. Rationale is in each record.

**Re-review.** By 2027-06-01, or earlier on any trigger in the records: a new meta-analysis, a population or catalogue change, an adverse signal, or a CCP diff that departs from these conditions.
