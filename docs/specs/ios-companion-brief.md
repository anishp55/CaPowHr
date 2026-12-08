# iPhone companion: kickoff brief

**Purpose:** hand-off from the planning conversation (2026-12-07/08) to the
session that writes `docs/specs/ios-companion.md`. Not a spec; decisions and
context only. Read `CLAUDE.md`, `AGENTS.md` and `docs/specs/calorie-fix.md` too.

## Owner's goals
1. **Live ride metrics on the iPhone** in real time: power, heart rate,
   cadence, speed, distance, time, calories, plus the **current power zone and
   HR zone**. This is the main deliverable.
2. **Heart rate from the Apple Watch** (CaPowHr's HR Source = Apple Watch).
3. *(Deferred)* Watch HR shown on the bike. That needs the iPhone to advertise
   as a BLE heart-rate monitor (watchOS apps can't be BLE peripherals). Showing
   zones in Grupetto is also deferred. Don't change Grupetto.
4. **Record to Apple Health:** done by the watch app; see `calorie-fix`.

## Decisions already made
- **The watch stays the recorder and BLE hub.** `HKWorkoutSession` on the watch,
  FTMS from Grupetto on the watch, workouts saved by the watch. Rides must
  still record without the phone.
- **The iPhone mirrors the session** (`startMirroringToCompanionDevice()` on
  the watch, `workoutSessionMirroringStartHandler` on iOS) and displays it. The
  watch sends live metrics about once a second with
  `sendToRemoteWorkoutSession(data:)`. The phone keeps its screen awake
  (`isIdleTimerDisabled`) during a ride. Display only at first; the iPhone as BLE
  hub was considered and rejected for now.
- **Zones are automatic. No manual entry anywhere.**
  - **HR zones:** Apple's system zones through the watchOS 27 / iOS 27 HealthKit
    workout zones API (WWDC26 session 207): `zoneConfiguration(for:)`,
    `HKLiveWorkoutBuilderDelegate.workoutBuilder(_:didUpdateWorkoutZone:)`
    (`HKLiveWorkoutZoneUpdate`), zones saved with the workout. Gate on
    `#available(watchOS 27, iOS 27)`; the watch target's minimum is watchOS 11.5.
  - **Power zones:** Apple's preferred cycling power zones if Health has an FTP
    (`cyclingFunctionalThresholdPower`). Otherwise custom zones from
    **95% of the best 20-minute power** in recent Health rides, set with
    `setCustomZoneConfiguration(_:for:)` **before** `beginCollection` (3–9
    zones). Otherwise show watts with "FTP pending".
  - The owner's Health had **no FTP value** on 2026-12-07 and recent rides were
    easy (64–92 W), so a best-20 FTP would currently read low. Apple's own FTP
    estimate might appear after a ride in Apple's Workout app with Grupetto
    paired as a power meter (untested).
- **Upstream removed a companion on 2026-09-03** (incomplete; broke App Store
  validation), and `CLAUDE.md` says "no code in the iOS target". The spec must
  add a `decisions.md` entry reversing that and update `CLAUDE.md` /
  `ARCHITECTURE.md`. This fork is for the owner's own devices, not the App Store.

## Open questions for the spec
- Start a ride **from the iPhone** (`HKHealthStore.startWatchApp(toHandle:)` +
  `WKApplicationDelegate.handle(_ workoutConfiguration:)`)? Not confirmed.
- Is the phone always on the bike during rides?
- Which metrics and layout on the phone (handlebar-mounted)?
- New Health **read** permissions for zones (FTP, resting HR, date of birth,
  past cycling power) and on which device they're requested.

## Environment and identifiers
- Owner's devices: Apple Watch **S12** (watchOS 27.2.1, UDID
  `00008320-000A8CDA0CE0000A`), iPhone **14 Pro "iAKP14"** (iOS 27.2.1).
  Peloton Bike+ with Grupetto (doudar fork, v0.0.64+), which sends FTMS
  power, cadence, speed and HR.
- Signing: owner's paid Individual team. Bundle prefix **`com.anishp55`**:
  `com.anishp55.CaPowHr` (iOS), `com.anishp55.CaPowHr.watchkitapp`,
  App Group `group.com.anishp55.CaPowHr`. **Xcode 27** (needed for the zones API).
- Xcode project changes (embedding the watch app in a real iOS app, iOS
  HealthKit capability, Info.plist keys) are done **in Xcode** by Codex or the
  owner. Never hand-edit `project.pbxproj`.

## How work flows (learned the hard way)
- Claude writes specs, tests and code in a cloud session and pushes branches;
  it **cannot build**. Codex on the owner's Mac builds, runs
  `scripts/verify.sh` and simulator runs, and pushes results. The owner
  reviews, locks tests and merges.
- Every `HANDOFF.md` names a **`docs/diag/` file** for results; Claude
  validates logs before asking the owner to decide or lock anything.
- Codex must **report every file it changes, with the diff**, even when the
  pre-commit hook blocks a commit (it does while tests are red).
- Red-phase tests are pushed red, because Claude and Codex are on different
  machines (see `calorie-fix` Deviations).
- **Simulator testing without taps:** DEBUG launch arguments
  `-virtualBikeWatts/-virtualBikeCadence/-virtualBikeSpeedMps` (fake bike) and
  `-autoRideSeconds/-autoPauseAtSeconds/-autoPauseSeconds` (scripted ride);
  `-calorieSource <raw>` overrides the setting for one launch. Logs:
  subsystem `capowhr`. The owner clicks the Health permission prompt once per
  simulator. **Reuse the simulator; never erase it.** Codex can't tap the
  simulator.
- The simulator has no Bluetooth and invents HR and energy. Real BLE, the Move
  ring and real calorie values need the watch.
- The owner's original AI-generated plan ("CaPowHr Companion iOS App &
  Calorie Tracking Fix", not in the repo) had errors, e.g. the FTMS Expended
  Energy flag is **bit 8**, not bit 9. Don't reuse it uncritically.

## Status when this brief was written
- `feature/calorie-fix` (this branch's base): verify green 41/41, simulator
  checks passed. The real-watch ride (AC22) is pending, then the PR.
  `chore/fork-setup` (signing, AGENTS.md) isn't merged to `main` yet.
- This branch, `feature/ios-companion`, starts from `feature/calorie-fix` so
  the virtual bike, scripted ride and logging are available. Rebase onto
  `main` once both earlier branches are merged.
