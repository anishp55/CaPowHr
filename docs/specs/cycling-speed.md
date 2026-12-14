# Cycling speed in Apple Health

**Status:** in progress — tests locked (`dbc9edc`), code pushed; green run, usage text and device ride pending. Approved by the owner 2026-12-13 (bikes only; 0 speed written as 0; no speed from wheel revolutions).
**Spec file:** `docs/specs/cycling-speed.md`  ·  **Tests:** `CaPowHr Watch AppTests/CyclingSpeedTests.swift`

## Problem / goal
Indoor rides saved by CaPowHr have power, cadence, distance and heart rate in Health, but no speed. The same ride recorded by Apple's Workout app (bike paired as a Health Device) shows a Speed chart in Fitness; CaPowHr's doesn't. Owner's comparison, 2026-12-13, Apple Watch S12 + Peloton Bike+ via Grupetto: Apple's 5-minute Indoor Cycle showed speed (13.1 mph avg), power and cadence; CaPowHr's ride showed power, cadence and distance only.

The PRD already promises speed in the Health save (`docs/PRD.md` §9: "the workout plus HR, power, cadence, distance, speed and active energy"). The code only does it for treadmills:
- The bike's speed already arrives: FTMS Instantaneous Speed → `BluetoothManager` → `WorkoutManager.btDidUpdateSpeed(mps:)`, and it's shown live and sent to the phone.
- `HealthKitManager.addSpeedSample(_:isRunning:)` writes only `.runningSpeed` / `.walkingSpeed`, and `btDidUpdateSpeed` calls it only for `.indoorRun` / `.indoorWalk`.
- `.cyclingSpeed` isn't in the Health write permissions.

Goal: an indoor ride saves the bike's speed as `cyclingSpeed` samples, so Fitness and Health show it like Apple's own workout.

HealthKit has the type: `HKQuantityTypeIdentifier.cyclingSpeed`, "a quantity sample type that measures how fast you are traveling while riding a bike" (https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/cyclingspeed).

## Acceptance criteria
**Which speed type each workout writes (pure logic)**
1. AC1: A new pure type maps the workout type to the speed sample to write: `.indoorCycle` → cycling speed, `.indoorRun` → running speed, `.indoorWalk` → walking speed, `.indoorRow` → none.
2. AC2: Speed is written only while the workout is running: no speed sample while paused (the existing pause guard in `btDidUpdateSpeed`), and none before start or after end.

**Health write**
3. AC3: During an indoor ride, each speed update from the bike writes a `cyclingSpeed` sample in m/s to the workout builder, at most one per second (same `minWriteInterval` throttle as power and cadence). A reported speed of 0 while the workout is running is written as 0, like power and cadence.
4. AC4: `.cyclingSpeed` is in the set of types CaPowHr asks to write. The set is exposed as a static list on `HealthKitManager` so a unit test can check it; the existing types stay in it.
5. AC5: Treadmill behaviour is unchanged: `.indoorRun` writes `runningSpeed`, `.indoorWalk` writes `walkingSpeed`, with the same throttle. Rowing writes no speed sample (unchanged).
6. AC6: Display-only mode (Health write denied) is unchanged: nothing is saved. If the user allows the workout but denies only Cycling Speed, everything else still saves and no error is shown (HealthKit permission is per type).

**Permission and copy**
7. AC7 (manual): On the first launch after updating, the watch shows the Health permission sheet again with Cycling Speed in it (the app already requests authorization on `ContentView` appear). Allowing it is all that's needed.
8. AC8: The watch app's Health write usage text (`NSHealthUpdateUsageDescription`) lists speed: "CaPowHr saves your indoor workouts, with heart rate, power, cadence, speed, distance, and calories." Changed in Xcode by Codex, not by hand-editing `project.pbxproj`.

**On the device**
9. AC9 (manual): After a ride on the Bike+ with this build, the workout in Fitness on the iPhone shows a Speed chart, and Health → Cycling Speed → Show All Data lists samples from CaPowHr for that ride.

## Out of scope
- Speed from wheel revolutions for CSC-only or power-meter-only setups. Speed samples come only from bikes that report speed (FTMS Instantaneous Speed), which is what `btDidUpdateSpeed` receives today.
- Average or max speed in the summary screen, FIT export, Strava upload: unchanged.
- The iPhone companion: it already shows live speed.
- Rowing in Health (owner, 2026-12-13: bikes only). HealthKit has `rowingSpeed` and `distanceRowing` (watchOS 11+); rowers report pace (s/500 m) and total distance, which `RowerSensorParser` already parses, but `btDidUpdateRower` saves neither. A separate spec, once a rower is available to test on.
- Any change to distance sources or distance samples.

## Design
- **Affected files:**
  - `CaPowHr Watch App/SpeedSampleKind.swift` (new, pure): `enum SpeedSampleKind { case cycling, running, walking }` and `static func forWorkout(_ type: WorkoutType) -> SpeedSampleKind?`. No HealthKit import, so the test target needs none (AC1).
  - `CaPowHr Watch App/HealthKitManager.swift`: `static let writeQuantityTypeIdentifiers: [HKQuantityTypeIdentifier]` (existing types + `.cyclingSpeed`), used to build `typesToWrite` (AC4); `addSpeedSample(_ mps: Double, kind: SpeedSampleKind)` replaces `addSpeedSample(_:isRunning:)` and maps the kind to `.cyclingSpeed` / `.runningSpeed` / `.walkingSpeed`; same throttle and builder call as today (AC3, AC5).
  - `CaPowHr Watch App/WorkoutManager.swift`: `btDidUpdateSpeed(mps:)` and `btDidUpdateTreadmill(_:)` call `addSpeedSample(mps, kind:)` when `SpeedSampleKind.forWorkout(currentWorkoutType)` isn't nil, keeping the existing `!isWorkoutPaused` guard (AC2, AC3, AC5). Distance logic after it is untouched.
  - Watch target build setting `INFOPLIST_KEY_NSHealthUpdateUsageDescription` (AC8), changed in Xcode.
- **Data / model changes:** one new HealthKit write type, `cyclingSpeed`. No UserDefaults keys, raw values, App Group or Codable changes.
- **Edge cases:**
  - No bike connected or no speed reported: no speed samples (nothing calls `btDidUpdateSpeed`).
  - Bike drops mid-ride: samples stop; they resume on reconnect. No gap-filling.
  - Paused: none (AC2).
  - Display-only mode / Cycling Speed denied: AC6.
  - Units: samples are always m/s; the km/mi setting affects display only.
  - Auto-save vs ask-every-time: unchanged; samples are on the builder and saved or discarded with the workout.
  - Virtual bike (DEBUG, simulator) already calls `btDidUpdateSpeed` (`WorkoutManager.swift` ~line 731), so a simulator ride exercises the new write path.
- **Risk paths touched (from CLAUDE.md):** Health data written (`HealthKitManager.swift`); App config/privacy (watch target Health usage text in `CaPowHr.xcodeproj/`). `WorkoutManager.swift` is touched only in the speed-write calls, not the `HeartRateSource` raw values.

## Plan
- [x] 1. Write failing tests for AC1–AC5 in `CaPowHr Watch AppTests/CyclingSpeedTests.swift` (Swift Testing), with a stub `SpeedSampleKind.forWorkout` returning nil and a stub `writeQuantityTypeIdentifiers` without `.cyclingSpeed`; Codex red run; human locks them.
- [x] 2. `SpeedSampleKind` (AC1).
- [x] 3. `HealthKitManager`: `writeQuantityTypeIdentifiers` with `.cyclingSpeed`; `addSpeedSample(_:kind:)` (AC3–AC5).
- [x] 4. `WorkoutManager`: write cycling speed for indoor rides through the new call (AC2, AC3, AC5).
- [ ] 5. Codex: Health usage text in Xcode (AC8); `scripts/verify.sh`; simulator virtual-bike ride with no Health errors in the log.
- [ ] 6. Owner: device ride on the Bike+ (AC7, AC9).
- [x] 7. Update docs (`decisions.md`: cycling speed written to Health). Candidate app-only slice for `main` / upstream later (no fork-only paths).

## Deviations
- Red phase (task 1) is pushed red: `CyclingSpeedTests.swift` plus stubs (`SpeedSampleKind` returns nil; `HealthKitManager.speedTypeIdentifier` returns `.walkingSpeed`; `writeQuantityTypeIdentifiers` lacks `.cyclingSpeed`). The stub commit also moves the existing write list into `writeQuantityTypeIdentifiers` (same types, so behaviour is unchanged); that refactor is what AC4's tests need. Red run: `docs/diag/cycling-speed-red.log` (build passed; 92 passed, 6 failed, as predicted).
- Found, not changed: treadmill speed is written from both `btDidUpdateSpeed` (which has the pause guard) and `btDidUpdateTreadmill` (which doesn't), so a paused treadmill workout can still save speed. AC5 keeps treadmill behaviour unchanged, so `btDidUpdateTreadmill` keeps its behaviour exactly (treadmill kinds only, no pause check). Worth its own small fix later.
