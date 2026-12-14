# Decisions log

Append-only. Newest at the bottom. Each entry: date, decision, why,
alternatives rejected. Entries before 2026-10-11 were reconstructed from git
history and code during workflow setup. **[?]** marks reasons inferred, not recorded.

---

### 2025-09-15 — Standalone watch app; equipment data over Watch estimates
- **Decision:** Record from BLE equipment directly on Apple Watch; write the app's own HR and distance samples and disable HealthKit's automatic collection of those types.
- **Why:** The machine's distance/HR is the ground truth for indoor work; letting both write would double-count totals (comment in `HealthKitManager.beginWorkout`).
- **Rejected:** Letting HealthKit auto-collect everything (double counting); phone-hosted recording.

### 2026-07-10 — Trim the 2.3 feature set
- **Decision:** Remove structured workouts, training zones/zone banner, and the tested-equipment log; make FIT export opt-in.
- **Why:** Barely surfaced in the UI (e.g. structured workouts defaulted to "Free" with no phases); reduce surface area before release.
- **Rejected:** Keeping little-used features.

### 2026-07-10 — Shared code lives in `Shared/`
- **Decision:** Deduplicate cross-target files (Keychain, Strava config) into `Shared/`.
- **Why:** Copies had drifted between targets.

### 2026-08-08 — Apple owns workout calories by default
- **Decision:** Active energy comes from Apple's HR-based estimate (matches the Move ring) unless the machine demonstrably reports rising energy and the user picked Equipment (`EnergyOwnership`). Made user-selectable 2026-08-25 (`calorieSource`).
- **Why:** Field report: a ride the machine scored ~375 kcal saved as ~62 kcal and dropped the Move ring. Machines without FTMS Expended Energy fell through to power-integrated energy, which reads far low.
- **Rejected:** Always trusting the machine; always ignoring it.

### 2026-08-08 — Two release trains
- **Decision:** `release/2.2.1` gets fixes only; `main` is relabeled 3.0 for new work.
- **Why:** Ship field fixes without waiting on 3.0 scope.

### 2026-08-08 — Declare `bluetooth-central` background mode; reconnect after drops
- **Decision:** Keep BLE alive in background and auto-reconnect the machine mid-workout.
- **Why:** `workout-processing` alone keeps the app running but not Core Bluetooth delivery while backgrounded (power/cadence gaps when the user crowned out). A device log then showed the bike dropping mid-ride and the app never reconnecting, because on disconnect it only rescanned. The log overturned the earlier diagnosis from field reports.

### 2026-08-22 — FTMS Control Point handshake
- **Decision:** Write Request Control + Start/Resume to the FTMS Control Point; discover only characteristics actually used.
- **Why:** [?] Not recorded in the commit; presumably some machines only stream or behave correctly once a client takes control. Not yet verified on hardware (STATE.md next step).
- **Rejected:** Passive notify-only.

### 2026-08-25 — Secrets via gitignored local xcconfig
- **Decision:** Track a blank `Config/Secrets.xcconfig` that includes gitignored `Secrets.local.xcconfig`.
- **Why:** Xcode Cloud must build from a clean checkout; secrets must not be in git.

### 2026-09-03 — Watch-only; remove the iOS companion
- **Decision:** Remove the incomplete iOS companion app and WatchConnectivity bridge; keep an empty iOS container target for App Store packaging.
- **Why:** Companion was incomplete; Strava OAuth works on-watch; ITMS validation needed a clean watch-only container.
- **Rejected:** Finishing the companion.

### 2026-10-10 — Share BLE logs via the share sheet
- **Decision:** BLE diagnostic logs are shared through the system share sheet (Messages/Mail).
- **Why:** The previous GitHub-issue upload required bundling a token in the app.
- **Rejected:** GitHub API upload with a bundled token.

### 2026-10-11 — Spec-driven, verify-don't-review workflow
- **Decision:** Full-Path changes go `/spec` → approval → `/build` (tests first, human-locked) → `/ship` (verify + independent reviewer). Enforcement by hooks: `scripts/verify.sh` gate on Stop and pre-commit, PreToolUse test lock.
- **Why:** The owner approves specs and uses the app rather than reading diffs; correctness has to be enforced mechanically.
- **Rejected:** Running the full verify on every Stop (90 s per reply). Instead it runs only when the build-relevant fingerprint changed. Also rejected adding SwiftLint during setup (new dependency).

### 2026-12-08 — Power owns cycling calories by default
- **Decision:** New Calorie Source `power` (the default when unset): on cycling workouts, the first power reading above 0 W takes `activeEnergyBurned` from Apple and CaPowHr writes watts × s ÷ 1004 J/kcal (`PowerEnergyAccumulator`). Apple Watch and Equipment are unchanged; explicit choices are kept. Spec: `docs/specs/calorie-fix.md`.
- **Why:** On an Apple Watch S12 (watchOS 27.2.1), `HKLiveWorkoutDataSource` collected no energy at all for these indoor rides (device and simulator), so 3.0 saved 0 kcal. The simulator then showed why (AC24): CaPowHr didn't request **read** access to Active/Basal Energy; with it, the same scripted ride saved Apple's estimate (23.4 kcal for 3 min, from simulated data). Power stays the default for cycling because it measures the work directly and doesn't depend on wrist sensors; Apple Watch is now a working fallback. The 2026-08-08 diagnosis ("power-integrated energy reads far low") was 2.2.1 dividing joules by 4184, i.e. mechanical work, ~4× too low. With 1004 J/kcal a 192 kJ ride books ~191 kcal against the watch's own 198.
- **Rejected:** Keeping Apple as the default (saves 0); subtracting basal energy (moves further from Apple's and Peloton's figures; owner chose gross); applying power to rowers and treadmills (efficiency differs; out of scope).

### 2026-12-10 — iPhone companion (reverses 2026-09-03 for this fork)
- **Decision:** Bring back an iPhone app as a companion, not a second recorder. The watch stays the recorder and BLE hub. The phone shows the live ride through HealthKit workout mirroring (`startMirroringToCompanionDevice` on the watch, 1 Hz `LiveRideSnapshot` messages) and can start a ride (`HKHealthStore.startWatchApp(with:)`). The phone reads Health (Cycling Power, preferred zones) and works out the FTP; it sends a `PowerZoneContext` to the watch over WatchConnectivity `updateApplicationContext`, and the watch applies custom power zones (`setCustomZoneConfiguration`, watchOS 27) and reports live HR and power zones. Spec: `docs/specs/ios-companion.md`.
- **Why:** The owner wants a large live display and to start rides from the phone. Health permissions are easier to approve on the phone. Mirroring carries the live data without a custom protocol, and the watch keeps working with no phone (AC28, confirmed on device).
- **Simulator stand-in:** HealthKit mirroring doesn't work between simulators ("Remote device is unreachable"; Apple forum thread 765469, FB12328242, FB14310200). A DEBUG-and-simulator-only WatchConnectivity transport (AC33) sends the same snapshots, so the phone screens can be tested end to end on the primary simulator pair. Real mirroring is proven only on devices.
- **Zone colours:** HR zones use Apple Fitness's colours (blue, cyan, lime, orange, pink); power zones use their own 7-colour scale, so the two never share a meaning by colour. Line graphs replace the zone bars.
- **Rejected:** The phone connecting to the bike itself (deferred; question carried to `phone-controls`); the phone recording the workout.

### 2026-12-10 — Fork branch model: `dev` for work, `main` kept upstream-clean
- **Decision:** All fork work happens on `dev` (the old `feature/ios-companion`, renamed; it already contains calorie-fix). Feature branches come off `dev` and merge back into it. `main` holds only app changes that could go upstream: each reaches `main` as a small PR from a branch cut from `main`, carrying only app files, and the same branches are offered upstream (lmmulcahy/CaPowHr). Fork-only material (Codex workflow and handoffs, `docs/diag/` logs, the simulator pair, the owner's app identity, the cross-machine rules) stays on `dev` only, in separate files so it is easy to leave out.
- **Why:** PR #1 would have put the fork's identity and workflow on `main`, and from there into any upstream PR.
- **Consequence:** `main` builds as upstream's app by default; the owner's app builds from `dev` (made flexible by the planned `app-identity` work).
- **Rejected:** Merging PR #1 into `main` and filtering later (closed unmerged).

### 2026-12-11 — App identity from `Config/Identity.xcconfig`
- **Decision:** The team, bundle-ID prefix and App Group come from build settings. The project's base configuration `Config/Identity.xcconfig` holds upstream's values and is identical on `main` and `dev`; it includes the fork-only `Identity.fork.xcconfig` (owner's team and `com.anishp55`) and a gitignored `Identity.local.xcconfig`. The App Group is always `group.<prefix>.CaPowHr`; Swift reads it from Info.plist (`AppIdentity`). Spec: `docs/specs/app-identity.md`.
- **Why:** The identity was typed into 32 places, so every project change carried the owner's identity toward `main`. Now `main` builds upstream's app, `dev` the owner's, with the same tracked file.
- **Rejected:** Different values in one file per branch (permanent difference and a merge conflict after slice 2); `#if` in Swift.

### 2026-12-13 — Indoor rides save the bike's speed as `cyclingSpeed`
- **Decision:** Indoor cycle workouts write the bike's reported speed (FTMS Instantaneous Speed) to Health as `cyclingSpeed` samples, at most one per second and never while paused; a reported 0 is written as 0. `SpeedSampleKind` picks the speed type per workout type (`docs/specs/cycling-speed.md`).
- **Why:** The PRD promised speed in the Health save, but rides saved none; Apple's own Indoor Cycle workout shows a Speed chart and CaPowHr's didn't (owner's comparison on the Bike+).
- **Rejected:** Deriving speed from CSC wheel revolutions for setups without bike speed (out of scope); rowing speed/distance in the same change (owner: bikes only; needs a rower to test).
