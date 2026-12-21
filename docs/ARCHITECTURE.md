# CaPowHr — Architecture (current state)

Describes the code on `main` as of 2026-10-11 (`df2d468`), plus the iPhone
companion and calorie-fix on `dev` (2026-12-10). Keep it true: update
it in the same PR as any structural change. `/drift` audits it.

## Targets
| Target | Platform | Role |
|---|---|---|
| `CaPowHr Watch App` | watchOS 11.5+ | The app: recorder and BLE hub. Bundle `<prefix>.CaPowHr.watchkitapp` (identity below), version 3.0. Runs without the phone (`WKRunsIndependentlyOfCompanionApp`) |
| `CaPowHrComplicationsExtension` | watchOS | WidgetKit complication: "Start <last type>" deep link |
| `CaPowHr` | iOS 18.0+ | iPhone companion (`<prefix>.CaPowHr`): live ride via workout mirroring, start a ride on the watch, Health reads for power zones. Embeds the watch app |
| `CaPowHr Watch AppTests` | watchOS | Swift Testing unit tests (parsers, estimators, energy, FIT) |
| `CaPowHr Watch AppUITests` | watchOS | Xcode-template launch tests only |
| `CaPowHr iOS UITests` | iOS | Companion UI tests on the demo feed (stale, paused, ended, graphs) |

**Identity** (`docs/specs/app-identity.md`): the project's base configuration is `Config/Identity.xcconfig`, which sets `DEVELOPMENT_TEAM`, `CAPOWHR_BUNDLE_PREFIX` and `CAPOWHR_APP_GROUP = group.<prefix>.CaPowHr` (upstream's values), then includes `Identity.fork.xcconfig` (a fork's own values, on the fork's branch only) and gitignored `Identity.local.xcconfig`. Bundle IDs, the companion ID, both entitlements and the `CaPowHrAppGroup` Info.plist key use these settings; Swift reads the App Group through `AppIdentity`.

Scheme `CaPowHr Watch App` builds/tests the watch side; scheme `CaPowHr` builds the iPhone app and runs its UI tests. Unit tests for `Shared/` run in the watch test target. Swift 5 mode, no third-party dependencies.

## Directory conventions
- `CaPowHr Watch App/`: all app code, flat (no subfolders). Views are `*View.swift`.
- `CaPowHr/`: iPhone-only code (`CompanionSession`, `ZoneContextPublisher`, `PhoneViews`, `CompanionDemoFeed`).
- `Shared/`: code compiled into both apps: the companion message and state types
  (`LiveRideSnapshot`, `CompanionRideState`, `RideHistory`, `CompanionFormatter`,
  `ZonePalette`), zone maths (`PowerZonePlan`, `BestTwentyMinutePower`,
  `PowerZoneContext`), the DEBUG simulator transport, plus `KeychainStore`, `StravaConfig`.
- `CaPowHrComplications/`: the widget extension.
- `Config/`: `Secrets.xcconfig` (tracked, blank) includes gitignored `Secrets.local.xcconfig` (real Strava keys).
- `docs/`: PRD, this file, decisions, `specs/<feature>.md`, `drift/`.
- `scripts/`, `.githooks/`, `.claude/`: workflow tooling (see `docs/WORKFLOW.md`).
- **Xcode project uses folder-synced groups** (`PBXFileSystemSynchronizedRootGroup`,
  objectVersion 77). Files added on disk join their target automatically, so
  `project.pbxproj` rarely changes and parallel worktrees rarely conflict on it.
  No XcodeGen/Tuist.

## Data flow
```
BLE peripheral ─notify─► BluetoothManager ─parse─► *SensorParser / BLEDataReader
                                │ delegate (BluetoothManagerDelegate)
                                ▼
HealthKit ◄──samples── HealthKitManager ◄──── WorkoutManager (ObservableObject, @Published state)
   │  HR/energy (delegate)        ▲                 │  + WorkoutTimer, WorkoutStatsTracker,
   └──────────────────────────────┘                 │    DistanceEstimator, CSCDistanceEstimator,
                                                    │    EnergyOwnership
                                                    ▼
                                         SwiftUI views (ContentView switches screens)
                                                    │ after save
                                                    ▼
                                StravaUploader → StravaClient → Strava API
```
- The watch `AppDelegate` (`@WKApplicationDelegateAdaptor`) owns the one
  `WorkoutManager` (environment object), so a start request from the phone
  (`handle(_ workoutConfiguration:)`) reaches it even with no view on screen.
  The app handles the `capowhr://start?type=` deep link from the complication.
- `ContentView` is a state machine over `WorkoutManager` flags:
  summary → awaiting save → active workout (Bike/Treadmill/Rower view by type) → `StartView`.
- `WorkoutManager` (~950 lines) is the coordinator: workout lifecycle, scan/connect,
  metric routing, HR source selection, distance strategy, calorie ownership,
  stale-metric zeroing (5 s), stop/save/discard.
- `BluetoothManager`: two-phase scan (unfiltered with RSSI, then narrowed to
  FTMS/CP/CSC after 5 s), connects, discovers only the characteristics used,
  subscribes, writes the **FTMS Control Point** (Request Control 0x00,
  Start/Resume 0x07), auto-reconnects trusted devices after drops.
- `HealthKitManager`: `HKWorkoutSession` + `HKLiveWorkoutBuilder`. Disables
  automatic collection of HR and distance (app writes its own samples) but
  leaves active energy to Apple unless power or the machine takes ownership.
  Requests read access to Active/Basal Energy; without it Apple's live energy
  estimate isn't collected (calorie-fix AC24).
- Calories (calorie-fix spec): with Calorie Source = Power (default) on cycling
  workouts, the first power reading > 0 W takes ownership (`EnergyOwnership`)
  and `PowerEnergyAccumulator` books watts × s ÷ 1004 J/kcal into
  `activeEnergyBurned` in 5 s intervals; flushed on pause and before
  `endWorkoutCollection`.
- DEBUG-only test tooling (`VirtualBike.swift`): `-virtualBikeWatts/…Cadence/
  …SpeedMps` feeds fake bike data through the BLE delegate entry points;
  `-autoRideSeconds/-autoPauseAtSeconds/-autoPauseSeconds` runs a scripted
  ride (start, pause, stop, save). Energy logs: subsystem `capowhr`, category
  `energy`.
- iPhone companion (spec `ios-companion`):
  ```
  iPhone ZoneContextPublisher ─Health reads─► FTP ─WCSession applicationContext─► watch ZoneContextReceiver
                                                                                  └► AppSettings.powerZoneContext
  watch WorkoutManager ─1 Hz LiveRideSnapshot─► HKWorkoutSession.sendToRemoteWorkoutSession
        (mirroring starts once the session is .running)        │
                                                               ▼
  iPhone CompanionSession (workoutSessionMirroringStartHandler) ─► CompanionRideState ─► RideView
  iPhone StartView ─HKHealthStore.startWatchApp(with:)─► watch AppDelegate.handle(_ workoutConfiguration:)
  ```
  The watch applies custom power zones before `beginCollection` and sends HR and
  power zones (from `workoutBuilder(_:didUpdateWorkoutZone:)`) in the snapshot.
  The phone marks the ride stale after 3 s without a snapshot. Simulators can't
  mirror, so DEBUG simulator builds send the same snapshots over
  WatchConnectivity instead (`SimulatorCompanionTransport`, AC33).
  Recovery (spec `mirroring-recovery`): `MirroringRecoveryPolicy` (pure) decides
  when the watch retries `startMirroringToCompanionDevice` (5 s timeout,
  2/4/8/16/30 s backoff), probes after a disconnect, and falls back to
  WatchConnectivity messages (`CompanionMessageTransport`) after 10 s without
  mirroring. On foreground the phone sends a `MirroringRequest` when it has no
  live ride. The watch records mirroring events in `MirroringLog`
  (`RideLogStore`, shared from Settings) because watchOS doesn't keep app logs.
- Pure, unit-tested logic: `CyclingSensorParser`, `TreadmillSensorParser`,
  `RowerSensorParser`, `BLEDataReader`, `DistanceEstimator`,
  `CSCDistanceEstimator`, `EnergyOwnership`, `PowerEnergyAccumulator`,
  `VirtualBikeConfig`, `ScriptedRideConfig` (no unit test; DEBUG only), `FITExporter`, `DistanceFormatter`,
  and the `Shared/` companion and zone types listed above.

## Data model & persistence
| Store | Key / item | Owner | Format |
|---|---|---|---|
| UserDefaults.standard | `heartRateSource` | `HeartRateSource` | `"auto"`, `"bike"` (=Equipment, legacy raw value), `"watch"` |
| | `distanceUnit` | `AppSettings` | `"miles"` / `"kilometers"` (default miles) |
| | `calorieSource` | `AppSettings` | `"power"` (default when unset) / `"appleWatch"` / `"equipment"` |
| | `workoutSaveMode` | `AppSettings` | `"askEveryTime"` / `"autoSave"` |
| | `lastWorkoutType` | `AppSettings` | `"indoorCycle"`/`"indoorRun"`/`"indoorWalk"`/`"indoorRow"` |
| | `fitExportEnabled`, `stravaSyncEnabled` | `@AppStorage` | Bool |
| | `bikeMetricsLayout`, `treadmillMetricsLayout`, `rowerMetricsLayout` | `WorkoutMetricsLayout` | `[String]` of 4 metric raw values |
| | `trustedBLEDevices` | `TrustedDeviceStore` | JSON `[TrustedDevice]` (id, name, deviceType, lastConnectedAt) |
| | `powerZoneContext` | `AppSettings.powerZoneContext` | JSON `PowerZoneContext` v1 (preferred-zones flag, FTP) from the phone |
| App Group `$(CAPOWHR_APP_GROUP)` (Info.plist `CaPowHrAppGroup`) | `lastWorkoutType` | mirrored for the complication | same raw values |
| Keychain service `com.capowhr.strava` | `strava_access_token`, `strava_refresh_token`, `strava_expires_at`, `strava_athlete_id` | `StravaAuthManager` via `KeychainStore` | strings |
| HealthKit (read, watch) | heartRate, activeEnergyBurned, basalEnergyBurned, cyclingPower | `HealthKitManager` | — |
| HealthKit (iPhone) | read: workouts, cyclingPower, cyclingFunctionalThresholdPower (FTP, or 95% of best 20 min over 90 days); share: workouts | `CompanionSession`, `ZoneContextPublisher` | — |
| WatchConnectivity | application context key `powerZoneContext` | iPhone → watch | JSON `PowerZoneContext` |
| WatchConnectivity | application context key `effortContext` (same dictionary) | iPhone → watch | JSON `EffortContext` v1 (max HR over 12 months, latest resting HR) |
| UserDefaults.standard (watch) | `effortContext` | `AppSettings.effortContext` | JSON `EffortContext` v1 |
| HealthKit (watch, effort) | share `workoutEffortScore`, `estimatedWorkoutEffortScore`; zero-length samples related to the saved workout | `HealthKitManager` | HK samples (`appleEffortScore`) |
| Workout mirroring | `LiveRideSnapshot` v1 (optional `averageHeartRateBpm`, `hrZoneSeconds`, `powerZoneSeconds` since ride-zone-bars; older builds ignore them) | watch → iPhone, 1 Hz | JSON |
| WatchConnectivity messages | `liveSnapshot` (`LiveRideSnapshot` v1), `rideEnded` | watch → iPhone, only while mirroring is down | JSON / Bool |
| WatchConnectivity message or user info | `mirroringRequest` (`MirroringRequest` v1) | iPhone → watch, on foreground with no live ride | JSON |
| Files (watch) | `Application Support/mirroring-log.json` | `MirroringLog` | JSON `RideLogStore` (last 3 rides, ≤1 MB) |
| HealthKit (write) | workout; heartRate, cyclingPower, cyclingCadence, activeEnergyBurned, distanceCycling, distanceWalkingRunning, runningSpeed, walkingSpeed | `HealthKitManager` | HK samples |
| Files | `Documents/BLELogs/ble-session-<ts>.jsonl` | `BluetoothLogManager` | JSON Lines `BLELogRecord` |
| Files | `tmp/CaPowHr-<epoch>.fit` | `FITExporter` | minimal FIT activity |

No migrations exist; persistence compatibility relies on keeping raw values stable.

## External APIs / services
- **BLE GATT**: services 0x1826 FTMS, 0x1818 Cycling Power, 0x1816 CSC;
  characteristics 0x2AD2 Indoor Bike, 0x2ACD Treadmill, 0x2AD1 Rower,
  0x2A63 Power, 0x2A5B CSC, 0x2AD9 FTMS Control Point (write), 0x2ADA FTMS Status.
  Reference: `FTMS_v1.0.pdf` in the repo root.
- **Strava**: OAuth via `ASWebAuthenticationSession` on the watch
  (`capowhr://strava-callback`, scope `activity:write`); token exchange/refresh
  at `/oauth/token`; `POST /api/v3/activities` (manual activity, not a FIT
  upload). Client ID/secret come from `Secrets.local.xcconfig` → Info.plist.
- **HealthKit**, **WidgetKit**. No backend of our own.

## Build / deploy
- Local: `scripts/verify.sh` (simulator by UDID; see CLAUDE.md).
- Release: Xcode Cloud (workflow configured in App Store Connect; manifest at
  `CaPowHr.xcodeproj/xcshareddata/xcodecloud/`), builds `main` from a clean
  checkout with the blank tracked `Secrets.xcconfig`. No GitHub Actions.
- Background modes: `bluetooth-central` (UIBackgroundModes), `workout-processing` (WKBackgroundModes).
- Release trains so far: `release/2.2.1` (shipped, tag `v2.2.1`); `main` = 3.0.

## Known debt (observed, not judged)
- `WorkoutManager` is large and untested directly; tests cover the pure helpers.
- Unit tests live in one 463-line file; new features add their own files.
- 8 compiler warnings (deprecated `onChange(of:perform:)`, an unused variable in `StravaUploader`).
- UI tests are the Xcode template (launch only). If UI regressions become a
  problem, consider a few XCUITest flows (start → stop → summary) or
  snapshot tests. That would need a dependency for snapshots, so ask first.
