# HANDOFF — feature/ios-companion: make the pair a real companion + rerun simulator scenarios (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(see Deviations, "Phone verify run"). Results go in:
- **`docs/diag/ios-companion-pair-verify.log`** (verify)
- **`docs/diag/ios-companion-demo.log`**, **`-ride.log`**, **`-phone-start.log`**
  and the PNGs in **`docs/diag/ios-companion/`** (the script overwrites the
  old logs)

## Context
The last run failed at install: the iOS app was still marked as an empty
watch-only shell. Claude rewrote `CaPowHr/Info.plist`: the two shell keys are
gone, and a launch screen and scene manifest are added. The watch target
still says watch-only, which only Xcode should change.

## Steps
1. `git pull` on `feature/ios-companion`.
2. **In Xcode**, watch target **CaPowHr Watch App**, Debug and Release
   (Build Settings → Info.plist values, or General → Deployment Info):
   - `WKWatchOnly` (Watch-only App): remove it, or set to **NO**.
   - `WKRunsIndependentlyOfCompanionApp` (Supports Running Without iOS App
     Installation): **YES**.
   - `WKCompanionAppBundleIdentifier`: **com.anishp55.CaPowHr**.
   Change nothing else. If Xcode adds or changes anything else on its own
   (embedding, schemes), keep it, but list it in the report.
3. `scripts/verify.sh` (usual watch simulator; don't erase it). Expect PASS:
   build, ios build, 74 unit tests. Copy `.claude/last-verify.log` to
   `docs/diag/ios-companion-pair-verify.log` and append `=== git state ===`
   with `git status --porcelain` and `git log -1 --format=%H`.
4. If verify passed, run in order (never erase a simulator):
   ```
   scripts/sim-companion.sh demo
   scripts/sim-companion.sh ride
   scripts/sim-companion.sh phone-start
   ```
   If the script says `simctl privacy` can't grant Health, ask the owner to
   open CaPowHr once on each simulator and tap Allow, then rerun that
   scenario. A `TIMEOUT` result is still a result: keep the log and go on.
   If the phone install fails again, stop and report its error.
5. Commit the project change, the verify log, the scenario logs and the PNGs
   (`ios-companion: companion pairing + simulator runs`) and push. Never use
   `--no-verify`.

## What Claude expects
Same as the last handoff:
- **demo:** a DONE result, with phone screenshots of the live, stale, Run and
  ended screens.
- **ride:** the zone context from the phone (FTP 200) reaches the watch;
  custom zones `[110, 150, 180, 210, 240, 300]`; the watch mirrors and sends
  about 180 snapshots, and the phone receives them.
- **phone-start:** `startWatchApp indoorCycle: success=true`, then the same
  as **ride**.

Whether the simulators mirror at all is still unknown. "Remote device is
unreachable" with the phone app running is a finding, not a failure.

## Report back
- Final commit hash; the VERIFY SUMMARY block or the first errors.
- Each scenario's `=== SIM-COMPANION SUMMARY ===` block.
- Every file you changed, with its diff (`project.pbxproj` included).
- Whether the owner had to tap Allow.
