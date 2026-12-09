# HANDOFF — feature/ios-companion: find what broke watch heart rate (Codex + owner)

Read `AGENTS.md` and `CLAUDE.md` first. Results go in
**`docs/diag/ios-companion-hr-bisect.md`** (one section per test).

## Problem
On the companion build (`bf62f8c`), a ride started from the phone showed
**no heart rate on the watch** ("-- BPM"; HR source Apple Watch). A build
of **`608c03d`** (calorie-fix, watch-only) records HR fine (owner's 8:24 PM
ride: 112 bpm average). `608c03d` is the base of this branch, so the cause
is in one of these commits:

| Commit | Watch change |
|---|---|
| `474c25b` | shared code + `powerZoneContext` setting only |
| `f16bf2d` | watch wiring: `AppDelegate` owns `WorkoutManager`, Cycling Power read, zones, mirroring (still watch-only) |
| `12c0723` | watch app becomes the iPhone app's companion (`WKWatchOnly` NO) |
| `bf62f8c` | mirroring waits for `.running` (current branch head) |

Claude's top suspect is `12c0723`: as a companion, the watch app's Health
permissions may now be tied to the iPhone app, which doesn't request Heart
Rate.

## How to test a commit
- Build from a **worktree**, so the branch doesn't move:
  `git worktree add ../capowhr-<commit> <commit>`.
- Install with the usual Debug device install on the owner's S12 (and the
  iPhone 14 Pro for companion builds, `12c0723` and `bf62f8c`). **Don't
  delete the watch app.** If going back to a watch-only build means you have
  to uninstall, stop and ask the owner first: uninstalling removes the
  trusted bike and settings.
- Owner: start a **2-minute ride on the watch** (not from the phone) with HR
  source Apple Watch, and note whether HR shows within 15 s. Then stop and
  save.
- Before each ride, on the iPhone: **Health → profile → Privacy → Apps**,
  then record every CaPowHr entry and whether **Heart Rate** is allowed under
  "read".

## Order (stop as soon as the answer is clear)
1. **`bf62f8c`, started on the watch.** HR shows → the bug is only in
   phone-started rides; then do one 2-minute ride started from the phone's
   Ride button on the same build, and stop.
2. HR missing in 1 → **`f16bf2d`** (watch-only, with the wiring).
   - HR shows → the cause is `12c0723` (pairing). Stop.
   - HR missing → test **`474c25b`**. HR shows → the cause is `f16bf2d`;
     missing → `474c25b`.
3. After the last test, reinstall **`bf62f8c`** if the owner wants the
   companion on the devices, or `608c03d` if they want a known-good watch for
   tomorrow's ride. Ask which.

## Report
`docs/diag/ios-companion-hr-bisect.md`: for each test, the commit, how it was
installed, the Health → Apps entries and their Heart Rate setting, and
whether HR showed (and whether the ride saved with HR in Health). Commit it
(`ios-companion: HR bisect results`) and push. Remove the worktrees
afterwards. Report every file you changed (none outside `docs/diag/` is
expected).
