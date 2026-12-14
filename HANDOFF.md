# HANDOFF — `cycling-speed`: green run, usage text, device install (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Work on branch
**`feature/cycling-speed`**. Spec: `docs/specs/cycling-speed.md`.
Results go in **`docs/diag/cycling-speed-green.log` on `feature/cycling-speed`**.

## Context
The owner locked `CyclingSpeedTests.swift` (`dbc9edc`). Claude pushed the
implementation (`SpeedSampleKind`, `HealthKitManager`, `WorkoutManager`).
Nothing has been built.

**Allowed scope:** compile-error fixes only in `CaPowHr Watch App/SpeedSampleKind.swift`,
`HealthKitManager.swift` and `WorkoutManager.swift` (report each with its diff;
stop if a fix would change behaviour), plus the one Xcode build-setting change in
step 3. Never edit `CyclingSpeedTests.swift` (locked).

## Steps
1. `git fetch origin && git switch feature/cycling-speed && git pull`. `git status` clean.
2. `VERIFY_UI=1 scripts/verify.sh`. Expect RESULT: PASS, **unit tests 98 passed, 0 failed**, UI tests passing.
3. **In Xcode:** target `CaPowHr Watch App`, Build Settings, Debug and Release:
   `INFOPLIST_KEY_NSHealthUpdateUsageDescription` =
   `CaPowHr saves your indoor workouts, with heart rate, power, cadence, speed, distance, and calories.`
   `git diff CaPowHr.xcodeproj/project.pbxproj` shows exactly those 2 lines changed.
4. `VERIFY_UI=1 scripts/verify.sh` again. Expect the same PASS.
5. Commit only `CaPowHr.xcodeproj/project.pbxproj` (`cycling-speed: Health write prompt mentions speed`) and push.
6. Simulator ride on the primary pair: start an Indoor Cycle with the virtual bike for about a minute, end and save.
   The console must show no `Error adding speed sample` lines.
7. Install on the owner's devices from this branch (phone and watch, identity from `Config/Identity.fork.xcconfig`;
   don't uninstall first, so settings and permissions are kept). The watch app will show the Health
   permission sheet once on next launch (new Cycling Speed write type).
8. Write `docs/diag/cycling-speed-green.log`: HEAD commit, both VERIFY SUMMARY blocks, the pbxproj diff,
   the simulator console lines mentioning speed or HealthKit errors from step 6, installed bundle IDs and
   versions on phone and watch, `git status --porcelain`. Commit only the log and push.

## Report back
Both commit hashes, the VERIFY SUMMARY blocks, every file you changed with its diff, the step 6
result, the install result, and anything that didn't match.
