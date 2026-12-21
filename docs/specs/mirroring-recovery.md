# Mirroring recovery

**Status:** approved (owner, 2026-12-21)
**Spec file:** `docs/specs/mirroring-recovery.md`  ·  **Tests:** `CaPowHr Watch AppTests/MirroringRecoveryTests.swift` (pure types); AC8 is a UI test added after the pure tasks

## Problem / goal
Sometimes the phone starts the ride on the watch but never shows it live. The ride stays on "Waiting for watch…" until the end. The cause is in the watch code (`dev` @ `b893004`):
- `beginMirroringIfWanted()` clears `wantsMirroring` before calling `startMirroringToCompanionDevice`. If the call fails, nothing tries again. If it never completes (reported on Apple's forums), `isMirroring` stays false.
- `didDisconnectFromRemoteDeviceWithError` sets `isMirroring = false`, and `sendCompanionSnapshot()` sends only while it's true. Apple says a running primary session reconnects by itself and gives the phone a new session through `workoutSessionMirroringStartHandler`, but the watch never sends to it.
- The phone's `attach()` calls `mirroringStarted()`, which wipes the ride history. A session that arrives mid-ride would reset the graphs.

The goal is to get the live ride back on the phone **within the same workout session**, without restarting the ride and without affecting recording.

**Device findings, 2026-12-20 ride** (`docs/diag/mirroring-recovery/findings.txt`, `7369e73`): the phone's start request reached S12 and was acknowledged at 18:32:02. The phone never received a mirrored session. The phone app was suspended at 18:32:05. Apple Fitness on the phone sent two watch-launch requests with mirroring at 18:32:23 and 18:32:47, with nothing opened or tapped in Fitness (owner, 2026-12-21). The owner relaunched the CaPowHr iOS app twice after the mirror failed to start, which likely lines up with those two requests; how a CaPowHr launch leads to a Fitness request is unexplained. Whether the watch called `startMirroringToCompanionDevice`, and how it failed, can't be told: watchOS kept neither our log lines nor any workout-session records. A later phone healthd restart (19:56) tried to recover a mirrored session and timed out at 20:17.

## Acceptance criteria
**Pure policy** (`Shared/MirroringRecoveryPolicy.swift`, no HealthKit imports)

1. AC1: While the session is running, mirroring was requested and isn't up, the policy asks for a `startMirroringToCompanionDevice` attempt. Retries back off at 2, 4, 8, 16, then 30 s for each attempt after that. It stops when the session isn't running, when the ride ends or is discarded, or once mirroring is up.
2. AC2: An attempt with no completion after 5 s counts as failed and the next retry is scheduled. A late completion from an attempt that timed out is ignored unless it reports success, in which case mirroring counts as up.
3. AC3: Only one attempt runs at a time. If the watch's start-from-phone path and the `.running` change both ask for mirroring, that makes one attempt, not two.
4. AC4: After a remote disconnect the watch keeps sending snapshots as probes, one every 3 s, plus one start attempt following AC1. The first send that succeeds marks mirroring up and the normal 1 Hz sends resume. A failed probe changes nothing else.
5. AC5: Recovery never affects recording. A failed attempt or send leaves the timer, calories, samples and Health save unchanged. (Covered by the existing ride tests passing unchanged.)

**Fallback** (watch `CompanionSender` / phone `CompanionSession`)

6. AC6: If mirroring hasn't been up for 10 s in a row during a ride and WatchConnectivity says the phone is reachable, the watch sends the same `LiveRideSnapshot` with `sendMessage`. That's the device version of the AC33 transport. It stops as soon as mirroring is up again. The phone handles snapshots from either path the same way. Duplicates and older ones are already dropped by `sentAt` (ios-companion AC7).

**Phone**

7. AC7: If the phone gets a mirrored session while a ride is live or stale, it swaps the session and the delegate but keeps the phase, history and last `sentAt`. Only a session that arrives while idle or ended starts a new ride state.
8. AC8: The phone doesn't stay on "Waiting for watch…" for a whole ride when mirroring fails at start. With the AC6 fallback it goes live within about 12 s. (Simulator UI test: stand-in transport with the mirroring path forced to fail; device check is manual.)

7a. AC7a: When the phone app launches or comes to the foreground and has no live mirrored session, it sends a versioned `requestMirroring` WatchConnectivity message (`sendMessage`, falling back to `transferUserInfo`). If a ride is running, the watch treats it as a request for an immediate attempt under AC1 (resetting the backoff) and starts the AC6 fallback right away. With no ride running, the watch ignores it.

**Diagnostics**

9. AC9: Each attempt, timeout, failure, disconnect, recovery and fallback switch is logged under `CompanionDebugLog.companion` with the elapsed ride time. The log is DEBUG only, as now.
10. AC10: Because watchOS doesn't keep these lines on device, the watch also appends them to a rotating file (last 3 rides, capped at 1 MB) that **Share Ride Log** on the watch sends to the phone. Available in Release behind a settings toggle.

## Out of scope
- Making mirroring work between simulators (an Apple limitation).
- Phone controls (Pause/Resume/End). That's the `phone-controls` branch, but it will use this recovery.
- Any change to what's recorded or saved.

## Design
- **Affected files:** `CaPowHr Watch App/HealthKitManager.swift` (attempt and timeout, drop the one-shot `wantsMirroring`), `WorkoutManager.swift` (`sendCompanionSnapshot` follows the policy, not `isMirroring`), `CompanionSender.swift` (WC fallback), `Shared/SimulatorCompanionTransport.swift` (split into a device transport plus its simulator use), `CaPowHr/CompanionSession.swift` (`attach` mid-ride, receive WC snapshots on device), `Shared/CompanionRideState.swift` (a `sessionReplaced()` that keeps state).
- **Data / model changes:** none. Same `LiveRideSnapshot` v1 on both paths. No new stored keys.
- **Edge cases:** watch-only ride with no phone (attempts back off to 30 s and are only logged, AC28 still holds); phone app killed mid-ride; ride paused (the session stays running, recovery continues); display-only mode (no snapshots, no attempts); Discard during an attempt; a late completion after the ride ended.
- **Unverified:** whether calling `startMirroringToCompanionDevice` again on the same session is allowed. Apple's docs neither allow nor forbid it. The AC4 probe and AC6 fallback don't depend on it. Check on device with the AC9 log.
- **Risk paths touched (from CLAUDE.md):** HealthKit session lifecycle (mirroring only; no collection or save changes).

## Plan
- [ ] 1. Failing tests for AC1–AC4, AC6, AC7, AC7a, AC10 (pure: `MirroringRecoveryPolicy`, `CompanionRideState.mirroredSessionArrived`, `MirroringRequest`, `RideLogStore`) with stubs; red run on Codex; owner locks them
- [x] 2. `MirroringRecoveryPolicy` pure type (plus `MirroringRequest`, `RideLogStore`, `CompanionRideState.mirroredSessionArrived`)
- [x] 3. Watch: attempts with timeout, probes, wiring into `HealthKitManager` and `WorkoutManager`
- [x] 4. WC fallback on device (AC6), phone receive path, phone request on foreground (AC7a), watch log and Settings → Share Mirroring Log (AC10)
- [x] 5. Phone `attach` mid-ride (AC7)
- [ ] 6. UI test for AC8 on the primary simulator pair
- [ ] 7. Device checks: start from phone ×10; turn Bluetooth and Wi-Fi off and on again in the iPhone **Settings app** (Control Center doesn't cut the link); force-quit the phone app mid-ride. On each phone start, also check the phone log for Fitness "Requesting Apple watch workout app launch with mirroredStartData" within 60 s, and whether those starts are the ones that fail. Capture the AC9/AC10 logs in `docs/diag/`
- [ ] 8. Update ARCHITECTURE.md (fallback transport; done), decisions.md, STATE.md (close the "mirroring-disconnect" known issue after the device checks)

## Deviations
- Red-phase tests and stubs are pushed red (cross-machine workflow, `CLAUDE.fork.md`).
- Implementation (tasks 2–5) was written before the tests were locked, so Codex could do the red and green runs overnight while the owner slept (owner's request, 2026-12-21). The test file is unchanged since `1542d4f`; the owner checks that with `git diff 1542d4f -- "CaPowHr Watch AppTests/MirroringRecoveryTests.swift"` before locking.
- `feature/cycling-speed` (PR #6) is merged into this branch, because the devices run the speed build.
- AC10: the log is always recorded (no Release toggle), and it's shared from the watch's Settings → Share Mirroring Log with the system share sheet, not sent to the phone app.
- AC7a: the phone sends the request on every foreground without a live ride (not only on launch); queued `transferUserInfo` requests older than 60 s are ignored by the watch.
- AC6 decision and AC7a handling live in `MirroringRecoveryPolicy` so they're unit-tested; the WatchConnectivity send/receive itself is wiring.
