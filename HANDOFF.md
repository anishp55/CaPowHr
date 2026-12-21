# HANDOFF — effort-score: red + green runs, device install (Codex)

**Do this after the `feature/mirroring-recovery` HANDOFF is finished.**
Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/effort-score.md`. This branch is stacked on
`feature/mirroring-recovery`. The owner is asleep: work through the parts in
order without asking, push results as you go, record anything that fails.

Rules: never edit any test file (`CaPowHr Watch AppTests/EffortScoreTests.swift`
included) or weaken a test; code changes only as Part C allows; never
`--no-verify`; never erase a simulator; primary pair only.

## Part A — bring in mirroring-recovery's results
Only if mirroring-recovery's green run (its Part C) passed all unit tests.
Otherwise stop here and report.
1. `git fetch origin`, `git switch feature/effort-score`, `git pull`. Clean status.
2. `git merge --no-edit origin/feature/mirroring-recovery` (brings its logs and
   any compile fixes). If it conflicts, `git merge --abort` and stop: report it.
3. `git push origin feature/effort-score`.

## Part B — red run (tests + stubs)
1. `git switch --detach 8bcf9fb`, then
   `git merge --no-edit origin/feature/mirroring-recovery` (a throwaway local
   commit so the red run has the same compile fixes; never push it).
2. `scripts/verify.sh`. Expected to **fail** at unit tests: build PASS, ios
   build PASS, unit tests **122 passed, 12 failed** (every existing test passes;
   all 12 `EffortScoreTests` fail on the stubs).
3. Save `.claude/last-verify.log` plus every log line naming an
   `EffortScoreTests` test to `/tmp/effort-score-red.log`.
4. `git switch feature/effort-score`.

## Part C — green run (implementation) at the branch head
1. `scripts/verify.sh`. Expect PASS, unit tests **134 passed, 0 failed**.
2. **If the build fails:** fix compile errors only, only in:
   `Shared/EffortScore.swift`, `Shared/EffortContext.swift`,
   `CaPowHr Watch App/EffortCalculation.swift`, `CaPowHr Watch App/HealthKitManager.swift`,
   `CaPowHr Watch App/AppSettings.swift`, `CaPowHr Watch App/ZoneContextReceiver.swift`,
   `CaPowHr Watch App/WorkoutManager.swift`, `CaPowHr Watch App/WorkoutSummaryView.swift`,
   `CaPowHr Watch App/ContentView.swift`, `CaPowHr/ZoneContextPublisher.swift`,
   `CaPowHr/CompanionSession.swift`. Change only what the compiler requires.
   Commit as `effort-score: compile fixes`.
3. **If any unit test fails:** change no code; record each failure and skip Part E.
4. If unit tests pass: `VERIFY_UI=1 scripts/verify.sh`; record the result.
5. Save the verify log(s) plus every `EffortScoreTests` line to `/tmp/effort-score-green.log`.

## Part D — push the logs
Copy both `/tmp` logs to `docs/diag/effort-score-red.log` and
`docs/diag/effort-score-green.log`, add `=== git state ===`
(`git status --porcelain`, `git log -3 --format='%H %s'`) to the green log,
commit only those two files (`effort-score: red and green run logs`), push.

## Part E — device install (only if Part C's unit tests passed)
Install the Debug build of this branch's head in place on iAKP14 and S12, as
in `docs/diag/ios-companion-device-install.log`. It includes mirroring-recovery
and cycling-speed, so it replaces any install from the mirroring-recovery
handoff. If the devices can't be reached, record why. Write
`docs/diag/effort-score-device-install.log` (bundle IDs, versions, commit),
commit only that file, push.

## Report back
VERIFY SUMMARY blocks for B and C; any test that didn't do what's expected,
with its message; every file you changed with its diff; whether Part E
installed; final commit hash on `feature/effort-score`.
