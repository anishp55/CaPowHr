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

## Part 2: simulator check, AC21 (Codex runs it, the owner taps)
Codex can't tap the simulator, so the owner taps in the Simulator window
while Codex builds, launches and logs.

1. Codex: boot a watchOS simulator (by UDID), build and install the
   `CaPowHr Watch App` (Debug). Erase the app first if it was installed
   before, so the Calories setting is at its default (Power).
2. Codex: start the log stream into a file:
   `xcrun simctl spawn <UDID> log stream --level info --predicate 'subsystem == "capowhr"' > docs/diag/calorie-fix-sim.log`
3. Codex: launch with the virtual bike:
   `xcrun simctl launch <UDID> com.anishp55.CaPowHr.watchkitapp -virtualBikeWatts 150`
4. **Run 1 (owner taps):** accept Health permissions if asked, start
   **Indoor Cycle**, wait **3 minutes**, Stop, **Save**.
   Expected: `finishWorkout: … activeEnergyKcal=` about **26.9** (24.2–29.6).
5. Codex: relaunch with the same command. **Run 2 (owner taps):** start Indoor
   Cycle, ride **60 s**, **Pause 30 s**, Resume, ride **60 s**, Stop, Save.
   Expected: about **17.9** kcal (16.1–19.7); the pause adds nothing.
6. Codex: stop the stream, commit `docs/diag/calorie-fix-sim.log`
   (`calorie-fix: simulator AC21 log`), push, and report both saved values.

If the virtual bike never starts, the log has no `virtual bike on:` line:
say so, along with how the app was launched.
