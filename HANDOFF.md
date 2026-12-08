# HANDOFF — feature/ios-companion: watch wiring build + watch-only sim ride (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(plan tasks 6–8, watch side). Results go in:
- **`docs/diag/ios-companion-watch-verify.log`** (verify)
- **`docs/diag/ios-companion-watch-sim.log`** (simulator ride)

## Context
Claude wrote the watch side without a compiler: custom power zones, live zone
updates, mirroring to the iPhone with 1 Hz snapshots, start-from-phone
(`AppDelegate` now owns `WorkoutManager`), and the WatchConnectivity receiver
for the zone context. The iPhone side doesn't exist yet (still a
placeholder), so this run only checks that the watch builds, the tests still
pass, and a scripted ride behaves the same as before, plus the new log lines.

**Likely compile issue:** the names `currentZoneDuration`, `zoneGroup` and
`didUpdateWorkoutZone` on `HKLiveWorkoutZoneUpdate` come from Apple's docs,
but those docs disagree with themselves. If the build fails there or anywhere
else, **don't fix Swift**: stop and report the first errors verbatim.

## Steps
1. `git pull` on `feature/ios-companion`.
2. **In Xcode**, watch target **CaPowHr Watch App**, Debug and Release:
   set `NSHealthShareUsageDescription` to "CaPowHr reads your heart rate,
   energy and cycling power during indoor workouts to show them, your
   training zones and your calories." Change nothing else.
3. `scripts/verify.sh` (usual watch simulator; don't erase it). Expect PASS:
   build, ios build, 74 unit tests. Copy `.claude/last-verify.log` to
   `docs/diag/ios-companion-watch-verify.log`, then append `=== git state ===`
   with `git status --porcelain` and `git log -1 --format=%H`.
4. If verify passed: on the same watch simulator, start
   `log stream --predicate 'subsystem == "capowhr"' --style compact` into
   `docs/diag/ios-companion-watch-sim.log`. Then launch the Debug watch app
   with `-virtualBikeWatts 150 -autoRideSeconds 60`, the same way as the
   calorie-fix scripted ride. Health permission prompts may appear (the
   watch now also asks for Cycling Power read); if they block the run, stop
   and ask the owner to tap Allow, then rerun. Stop the log stream after the
   workout is saved.
5. Commit the project change and both logs
   (`ios-companion: watch wiring verify + sim ride`) and push. Never use
   `--no-verify`. If the hook blocks the commit, push nothing and report.

## What Claude expects in the sim log
- `[capowhr:zones] power zone status: ftpPending` (no zone context received
  yet; on watchOS 27).
- `[capowhr:companion] mirroring failed: …` or `mirroring started`; either is
  fine for now. No `sent snapshot` lines unless mirroring started.
- The usual `[capowhr:energy]` lines and `finishWorkout: saved=true`, as in
  the calorie-fix ride.

## Report back
- Final commit hash; the `=== VERIFY SUMMARY ===` block or the first errors.
- Every file you changed, with its diff (`project.pbxproj` included).
- The `companion` and `zones` lines from the sim log, and anything unexpected.
