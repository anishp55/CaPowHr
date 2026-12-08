# HANDOFF — feature/calorie-fix, AC24 energy read permission (Codex; owner clicks once)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/calorie-fix.md` (AC24).
Same simulator as before; **don't erase it**. Results go in
`docs/diag/calorie-fix-ac24-sim.log`. Report any file you change with its diff.

## Question being tested
With Calories = Apple Watch, does Apple's estimate start saving calories once
CaPowHr can **read** Active Energy and Basal Energy?

## Steps
1. **Before** (do this first, with the build already installed from the last
   round, before pulling):
   - Start the log stream:
     `xcrun simctl spawn <UDID> log stream --level info --predicate 'subsystem == "capowhr"' > docs/diag/calorie-fix-ac24-sim.log`
   - `xcrun simctl launch <UDID> com.anishp55.CaPowHr.watchkitapp -virtualBikeWatts 150 -autoRideSeconds 180 -calorieSource appleWatch`
   - Wait for `finishWorkout:`; note `activeEnergyKcal` (expected ≈ 0). Terminate the app.
2. `git pull` (adds the two read permissions), `scripts/verify.sh` (must pass),
   build and install **over** the existing app.
3. Launch once without arguments:
   `xcrun simctl launch <UDID> com.anishp55.CaPowHr.watchkitapp`.
   Ask the owner to click **Allow** for the new Active/Basal Energy read
   permission. Terminate the app.
4. **After:** same launch command as step 1, with `-calorieSource appleWatch`.
   Wait for `finishWorkout:`; note `activeEnergyKcal`.
5. Stop the stream. Copy `.claude/last-verify.log` to
   `docs/diag/calorie-fix-ac24-verify.log`. Commit both logs
   (`calorie-fix: AC24 simulator before/after`), push, and report the two
   `activeEnergyKcal` values.

Notes: `-calorieSource appleWatch` only overrides the setting for that launch;
it doesn't change the stored choice. With Apple owning calories, the log
won't show `power took ownership` or `power energy` lines. That's expected.
