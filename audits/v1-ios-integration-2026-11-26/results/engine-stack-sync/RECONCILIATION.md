# Engine PR stack brought up to the integration: reconciliation records

Front A, 2026-12-02. The engine stack (#117 → #150 → #166) was 160 commits behind `claude/v1-ios-integration` (`5235013b`).
Each branch takes the integration by a **merge**, bottom-up (#117, then #150, then #166); no history is rewritten.

## What broke, and why

- The merge changes **no CoachingCore byte**: the integration never touched `CoachingCore/` since the stack's base (`6bc43620`).
- Since CCP79-AMENDMENT-3 every amendment record binds the **CoachingHost production bundle** by sha256. The bundle also links one
  non-CoachingCore module, the shared `ios/Packages/CoachingPresentation/Facade/app-projections.mjs`. The integration changed it
  (CCP-ONB-1, #109, `2e35f9c4`), so the relinked bundle has new bytes.
- Result: the verifier of the amendment in force fails with exactly one line, "the production bundle is not the one the record binds",
  and `v1san-runtime-integrity.test.mjs` fails its bundle assertion. Nothing else.

## Design: one reconciliation record per branch, beside the chain

A record is written once and never rewritten (HISTORICAL_TEST_POLICY). So each branch gets a new **reconciliation record**, shaped like an
amendment record with **no amended file**, written by its own verifier (a copy of the in-force verifier's structure):

| Branch | Reconciles | Revision | Record | Verifier |
|---|---|---|---|---|
| #117 | CCP79-AMENDMENT-4 | `REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-1` | `CoachingCore/v1/INTEGRATION_RECONCILIATION_1_V1.json` | `CoachingCore/scripts/v1-integration-reconciliation-1.mjs` |
| #150 | CCPD24-AMENDMENT-5 | `REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-2` | `CoachingCore/v1/INTEGRATION_RECONCILIATION_2_V1.json` | `CoachingCore/scripts/v1-integration-reconciliation-2.mjs` |
| #166 | I161-REDFLAG-AMENDMENT-8 | `REPMILE-COACHINGCORE-V1-INTEGRATION-RECONCILIATION-3` | `CoachingCore/v1/INTEGRATION_RECONCILIATION_3_V1.json` | `CoachingCore/scripts/v1-integration-reconciliation-3.mjs` |

`--check` proves:

1. the chain records are byte-identical to their own commits;
2. every file the amendment in force binds is byte-identical and the runtime reads exactly those files (the record's `filesDigest` equals
   the amendment's);
3. nothing changed in `CoachingCore/` since BASE (the branch head before the merge) except the files the record declares (its verifier,
   itself, and the repointed test infrastructure); nothing untracked;
4. MERGE has exactly the parents BASE and the integration commit (#117), or BASE and the updated branch below, which contains the integration
   commit (#150, #166); the branch below's own reconciliation files are declared as carried;
5. the production bundle is consistent (manifest sha, CoachingCore modules = bound sources, assets = bound data, export gate 0, pinned in
   `BundlePin.swift`);
6. against the build manifest at the in-force record's commit (the bundle it recorded): same CoachingCore modules at the same sha256, same
   assets manifest, same entry, and the **only** modules that differ are the declared relinked ones, each byte-equal to the integration commit.

The runtime-integrity test is repointed to the reconciliation record (procedure step 3, HISTORICAL_TEST_POLICY section 4 rule 1): its class
checks are unchanged; the in-force amendment verifier joins the earlier ones (it may fail only on the bundle and on declared files). The
historical layer changed, so a new layer record is written once per branch (`-4R`, `-5R`, `-8R`). The superseded verifiers (the in-force
amendment's, and the reconciliation of the branch below) join test 5's list of earlier verifiers, which may fail only on declared files and on the
relinked bundle.

At #166 the shared fixtures are recaptured under the PLAN-2A view (`capture-fixtures.mjs`, planQuality:true), including the 10 `onb-*` fixtures
CCP-ONB-1 brought; the facade reproduces 108/108.

## Why not the alternatives

- Rewriting the in-force record's `bundle` field: forbidden (records are written once).
- Leaving the bundle unrelinked: the integration's CCP-ONB-1 contract would be missing from the app.
- Putting the record outside `CoachingCore/`: the runtime-integrity test (inside `CoachingCore/test/`) has to name it anyway, and the
  chain lives in `CoachingCore/v1/`.

## Procedure per branch

1. Merge the branch below (or the integration for #117); regenerate the generated files (`build.sh`), recapture fixtures.
2. Commit the reconciliation verifier; `node CoachingCore/scripts/v1-integration-reconciliation-N.mjs --write --commit <HEAD>`; commit the
   record alone.
3. Repoint `v1san-runtime-integrity.test.mjs`, the titles in `test/HISTORICAL_TESTS.json`, `suite-manifest.mjs` LAYER_RECORD, the
   `build.sh` comment and `check-manifest.mjs`.
4. `python3 -I audits/v1-ios-integration-2026-11-26/results/engine-stack-sync/write_layer_record_NR.py`; commit the layer record alone.
5. Gates.

A later amendment written on top (AMENDMENT-9) binds the current bundle itself; the reconciliation record then becomes history like any
superseded record.
