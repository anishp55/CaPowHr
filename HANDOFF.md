# HANDOFF — feature/app-identity: install on the owner's devices (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/app-identity.md` (AC10). Results go in
**`docs/diag/app-identity-device-install.log`**.

## Context
The identity now comes from `Config/Identity.xcconfig` +
`Config/Identity.fork.xcconfig`; the values are unchanged (team `5PR69DX6MH`,
`com.anishp55.*`, `group.com.anishp55.CaPowHr`). What this checks: real
signing provisions the App Group through the `$(CAPOWHR_APP_GROUP)`
entitlement, and the apps install over the current ones keeping their data.

**Change no file except the log.** If Xcode wants to change signing, a team,
a bundle ID or a capability, or `git status` shows any change after
installing, don't commit it: put the diff in the log and report it.

## Steps
1. `git pull` on `feature/app-identity`. `git status` must be clean.
2. `scripts/verify.sh`. Expect PASS, 90 unit tests. If it fails, stop and
   report.
3. Install **Debug** builds on the owner's **iPhone 14 Pro** and **Apple
   Watch S12**, the same way as the ios-companion device install: run the
   **CaPowHr** scheme on the iPhone; run **CaPowHr Watch App** on the watch
   if the watch app didn't update. **Don't delete the existing apps first**
   (that would wipe the settings and data this checks).
4. Note any signing or provisioning message, and confirm the apps launch.
   Then `git status --porcelain` (must be empty apart from the log).
5. Write `docs/diag/app-identity-device-install.log`: commit hash, the
   VERIFY SUMMARY block, device names and OS versions, how each app was
   installed, every signing/provisioning message, and `git status`.
6. Commit only that log (`app-identity: device install`) and push. Never use
   `--no-verify`.
7. Tell the owner the apps are installed and give them the AC10 checks below.

## AC10 checks (owner, on the devices)
1. Watch app: Settings show the same values as before (calorie source, HR
   source, units, save mode); no new Health prompt.
2. Strava still shows as connected (if it was).
3. Start and end a short workout of a type other than the last one (e.g.
   Run if the last was Ride). The complication's button changes to that type.
4. iPhone app opens with no new Health prompt.

## Report back
Commit hash, the verify summary, how each app was installed, any signing
messages, and every file you changed with its diff (only the log should
appear).
