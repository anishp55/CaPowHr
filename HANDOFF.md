# HANDOFF — `cycling-speed`: red run (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Work on branch
**`feature/cycling-speed`** (cut from `dev`). Spec: `docs/specs/cycling-speed.md`.
Results go in **`docs/diag/cycling-speed-red.log` on `feature/cycling-speed`**.

## Context
Claude pushed the failing tests and stubs for the red phase. Nothing has been
built. This run proves the tests compile and fail exactly as predicted, before
the owner locks them.

**Allowed scope:** run things and write the log. Change no tracked file except
the log. If the build fails, **fix compile errors only** in
`CaPowHr Watch App/SpeedSampleKind.swift`, `CaPowHr Watch App/HealthKitManager.swift`
or `CaPowHr Watch AppTests/CyclingSpeedTests.swift`, change nothing else, and
report every change with its diff. If a fix would change behaviour, stop and report.

## Steps
1. `git fetch origin && git switch feature/cycling-speed` (tracking `origin/feature/cycling-speed`), `git pull`. `git status` clean.
2. `scripts/verify.sh` (unit tests only; no `VERIFY_UI`). It defaults to the primary pair in `scripts/sim-pair.env`.
3. Expected: **build passes**; unit tests **98 total: 92 passed, 6 failed**, so RESULT: FAIL.
   - The 90 existing tests all pass.
   - New tests that **fail** (stubs): `ac1_indoorRideWritesCyclingSpeed`,
     `ac1_ac5_treadmillsKeepTheirSpeedAndRowingWritesNone`, `ac2_speedSampleWhileRiding`,
     `ac3_cyclingKindWritesCyclingSpeedType`, `ac5_treadmillKindsKeepTheirTypes`,
     `ac4_writePermissionsIncludeCyclingSpeed`.
   - New tests that **pass** on stubs (expected): `ac2_noSpeedSampleWhilePaused`,
     `ac4_writePermissionsKeepTheExistingTypes`.
4. Write `docs/diag/cycling-speed-red.log` containing: the HEAD commit, the
   `=== VERIFY SUMMARY ===` block from `.claude/last-verify.log`, the name and
   result of every `CyclingSpeedTests` test, and `git status --porcelain`.
5. Commit only that log (`cycling-speed: red run log`) and push. The pre-commit
   hook only runs verify when Swift or project files are staged, so a log-only
   commit goes through.

## Report back
The commit hash, the VERIFY SUMMARY block, the result of each `CyclingSpeedTests`
test, every file you changed with its diff (none expected), and anything that
didn't match the expectation in step 3.
