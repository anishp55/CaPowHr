# HANDOFF — feature/ios-companion: red run for zone colours + graphs (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(AC34–AC36). Results go in **`docs/diag/ios-companion-chart-red.log`**.

## Task
Run the build and the unit tests with the new failing tests
(`CaPowHr Watch AppTests/IOSCompanionChartTests.swift`) and stubs
(`Shared/ZonePalette.swift`, `Shared/RideHistory.swift`). **Don't fix any
test or stub, and don't change any Swift or project file.** If the build
fails, stop and report the first errors verbatim.

## Steps
1. `git pull` on `feature/ios-companion`.
2. `scripts/verify.sh` (primary pair; never erase a simulator). It's
   expected to **fail** at the unit-test step.
3. `cp .claude/last-verify.log docs/diag/ios-companion-chart-red.log`, then
   append `=== git state ===` with `git status --porcelain` and
   `git log -1 --format=%H`.
4. Commit only that log (`ios-companion: chart red run log`) and push. Never
   use `--no-verify`.

## What Claude expects
- Build PASS, ios build PASS.
- All 74 existing tests pass (`CaPowHr_Watch_AppTests`, `CalorieFixTests`,
  `IOSCompanionTests`).
- `IOSCompanionChartTests`: 12 tests, **11 fail, 1 passes**
  (`ac34_noZone`: the stub returns gray, which is also the right answer for
  "no zone").

## Report back
Commit hash, the VERIFY SUMMARY block (or first errors), every file you
changed with its diff (only the log should appear), and anything that
differs from the above.
