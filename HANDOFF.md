# HANDOFF — feature/ios-companion: verify + install on the owner's devices (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(AC27, AC28: the owner's real-device rides). Results go in
**`docs/diag/ios-companion-device-install.log`**.

## Context
The simulators can't mirror a workout to the phone (a known Apple
limitation, see the spec's Deviations), so mirroring has to be checked on
real devices. One code change since the last run: the watch now starts
mirroring only once its workout session is running.

## Steps
1. `git pull` on `feature/ios-companion`.
2. `scripts/verify.sh` (usual watch simulator; don't erase it). Expect PASS:
   build, ios build, 74 unit tests. If it fails, stop and report the first
   errors; don't fix Swift.
3. Install **Debug** builds on the owner's **iPhone 14 Pro** and **Apple Watch
   S12**, the same way as previous device installs. The iPhone app is now a
   real app that embeds the watch app (companion pair,
   `WKRunsIndependentlyOfCompanionApp = YES`):
   - Run the **CaPowHr** scheme on the iPhone.
   - Make sure the watch app on the watch is the new build: run the
     **CaPowHr Watch App** scheme on the watch if it didn't update.
   Don't delete the existing watch app first; that would remove its
   settings and trusted bike.
4. Write `docs/diag/ios-companion-device-install.log` with: the verify
   summary block; the commit hash; the device names and OS versions; how
   each app was installed; and any signing or provisioning changes Xcode
   made (with diffs).
5. Commit that log (plus any project change Xcode made, listed with its diff)
   as `ios-companion: device install` and push. Never use `--no-verify`.
6. Tell the owner the apps are installed, so they can do the AC27 and AC28
   rides.

## Report back
- Commit hash, the verify summary, how each app was installed, and every
  file you changed with its diff.
