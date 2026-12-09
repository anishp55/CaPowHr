# HANDOFF — feature/ios-companion (Codex): three jobs, in this order

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`.
Report after each job: commits, the verify summary, every file you changed
with its diff. **Never erase or delete a simulator. Never use `--no-verify`.**

---

## Job 1 — primary simulator pair: Series 12 (46mm) + iPhone 13 (Mac only)

1. Create an iPhone 13 simulator on the newest iOS runtime that supports it:
   `xcrun simctl create "iPhone 13" com.apple.CoreSimulator.SimDeviceType.iPhone-13 <runtime id>`.
   If no installed iOS runtime supports iPhone 13, stop and tell the owner
   which runtimes you have.
2. Unpair the watch `3FA828A1-CC3E-4FC7-A310-179567BEDD69` from the iPhone
   18 Pro Max (`xcrun simctl unpair <pair id>`, which keeps both simulators),
   then `xcrun simctl pair 3FA828A1-CC3E-4FC7-A310-179567BEDD69 <iPhone 13 udid>`.
   Boot both and confirm `xcrun simctl list pairs` shows `(active, connected)`.
3. Put the iPhone 13 UDID in `SIM_PRIMARY_PHONE=` in `scripts/sim-pair.env`.
   Change nothing else.
4. Commit `scripts/sim-pair.env` (`Primary pair: Series 12 + iPhone 13`) and
   push. Report the UDID, runtime, pair id and state.

## Job 2 — verify + simulator runs with the mirroring stand-in (AC33)

Claude added a DEBUG, simulator-only path: the watch sends its 1 s
snapshots to the phone over WatchConnectivity, because mirroring can't work
between simulators. If the build fails, stop and report the first errors;
don't fix Swift.

1. `scripts/verify.sh`. Expect PASS: build, ios build, 74 unit tests. Save it
   as `docs/diag/ios-companion-sim-transport-verify.log`, then append
   `=== git state ===` with `git status --porcelain` and `git log -1 --format=%H`.
2. Run `scripts/sim-companion.sh demo`, then `ride`, then `phone-start`. If
   the script says simctl can't grant Health, ask the owner to open CaPowHr
   on **both** primary simulators and tap Allow (the watch prompt blocked the
   last `ride` run), then rerun that scenario.
3. Commit the verify log, the three scenario logs and the PNGs
   (`ios-companion: simulator runs with mirroring stand-in`) and push. Report
   each `=== SIM-COMPANION SUMMARY ===` block.

**What Claude expects in `ride` and `phone-start`:** `debug transport (AC33):
watch sent≈180 … ended=1`, `phone received≈180`, `phone ride ended=1`, and
phone screenshots showing live power (150 W), a power zone (Z3 at FTP 200),
time counting, then "Ride ended". HR shows "--" (the simulator has no heart
rate). `mirroring started` on the watch with "send failed" is expected and
harmless in the simulator.

## Job 3 — find what broke watch heart rate (owner's real iPhone 14 Pro + S12)

A ride started from the phone on build `bf62f8c` showed **no HR on the
watch**. **`608c03d`** (watch-only) records HR fine. The cause is in one of
these commits:

| Commit | Watch change |
|---|---|
| `474c25b` | shared code + `powerZoneContext` setting only |
| `f16bf2d` | watch wiring: `AppDelegate` owns `WorkoutManager`, Cycling Power read, zones, mirroring (still watch-only) |
| `12c0723` | the watch app becomes the iPhone app's companion (`WKWatchOnly` NO); Claude's top suspect |
| `bf62f8c` | mirroring waits for `.running` |

How to test a commit:
- Build from a worktree (`git worktree add ../capowhr-<commit> <commit>`) so
  the branch doesn't move. Use the usual Debug device install on the S12,
  and on the iPhone too for companion builds. **Don't delete the watch
  app.** If going back to a watch-only build needs an uninstall, ask the
  owner first.
- Before each ride, have the owner check iPhone **Health → profile →
  Privacy → Apps** and record each CaPowHr entry and whether **Heart Rate**
  read is on.
- The owner does a **2-minute ride started on the watch** (HR source Apple
  Watch) and notes whether HR shows within 15 s, then stops and saves.

Order (stop when the answer is clear):
1. `bf62f8c`, started on the watch. If HR shows, the bug is only in
   phone-started rides: do one phone-started 2-minute ride on the same build,
   and stop.
2. If HR is missing in 1: test `f16bf2d`. HR shows → the cause is
   `12c0723`. Still missing → test `474c25b`.
3. Ask the owner whether to leave `bf62f8c` or `608c03d` installed.

Write `docs/diag/ios-companion-hr-bisect.md` (one section per test: commit,
install method, Health → Apps entries with their Heart Rate setting, whether
HR showed and whether the ride saved with HR). Commit it (`ios-companion: HR
bisect results`), push, and remove the worktrees.
