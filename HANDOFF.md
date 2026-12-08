# HANDOFF — feature/calorie-fix, implementation (Codex, with the owner)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/calorie-fix.md`.
`CalorieFixTests.swift` is locked: never edit it.

## What's new
Tasks 2–6 implemented (none of it compiled yet):
`PowerEnergyAccumulator.swift`, `EnergyOwnership.swift`, `AppSettings.swift`,
`SettingsView.swift`, `VirtualBike.swift`, `WorkoutManager.swift`,
`HealthKitManager.swift`.

## Part 1: verify (Codex)
1. `git pull`; `git status --short` must be empty before you start.
2. `scripts/verify.sh`. **Expected: PASS**, all 41 unit tests (23 old + 18 new).
3. If it fails: fix **compile errors only**, in app code (never in the locked
   test file). If a locked test fails for a logic reason, **don't fix it**:
   stop and report the test name and its failure message.
4. Copy `.claude/last-verify.log` to `docs/diag/calorie-fix-verify.log`.
5. Commit everything you changed plus the log (message
   `calorie-fix: verify` or `calorie-fix: compile fixes + verify`) and push.
   If you changed any file, include `git diff` of it in your report, even if
   the commit failed.

## Part 2: simulator check, AC21 (Codex; the owner clicks once)
The scripted ride (AC23) starts, pauses, stops and saves on its own. The only
manual step is watchOS's Health permission screen, which no command can approve.

1. Boot a watchOS simulator (by UDID) and **reuse it for every run**. Don't
   erase it, or the permission has to be granted again. Build and install the
   `CaPowHr Watch App` (Debug). On first install, the Calories setting is at its
   default (Power).
2. Start the log stream into a file (leave it running for both runs):
   `xcrun simctl spawn <UDID> log stream --level info --predicate 'subsystem == "capowhr"' > docs/diag/calorie-fix-sim.log`
3. **First launch only:** `xcrun simctl launch <UDID> com.anishp55.CaPowHr.watchkitapp`.
   Ask the owner to click **Allow** (turn on all categories) on the Health
   screen in the Simulator window. Then terminate the app:
   `xcrun simctl terminate <UDID> com.anishp55.CaPowHr.watchkitapp`.
4. **Run 1:**
   `xcrun simctl launch <UDID> com.anishp55.CaPowHr.watchkitapp -virtualBikeWatts 150 -autoRideSeconds 180`
   Wait ~3.5 min until the log shows `finishWorkout:`. Expected
   `activeEnergyKcal` ≈ **26.9** (24.2–29.6). Terminate the app.
5. **Run 2:**
   `xcrun simctl launch <UDID> com.anishp55.CaPowHr.watchkitapp -virtualBikeWatts 150 -autoRideSeconds 120 -autoPauseAtSeconds 60 -autoPauseSeconds 30`
   Wait ~3 min until `finishWorkout:`. Expected ≈ **17.9** (16.1–19.7).
6. Stop the stream, commit `docs/diag/calorie-fix-sim.log`
   (`calorie-fix: simulator AC21 log`), push, and report both saved values.

If a run never reaches `finishWorkout:`, report the last `scripted ride:` and
`virtual bike` lines and whether an alert (e.g. Limited Permissions) is showing.
