# iPhone companion: live ride display and start from phone

**Status:** in progress (done on `dev`; PR to `main` pending, see `docs/decisions.md` 2026-12-10 branch model)
**Spec file:** `docs/specs/ios-companion.md`  ·  **Tests:** `CaPowHr Watch AppTests/IOSCompanionTests.swift`
**Brief:** `docs/specs/ios-companion-brief.md` (decisions carried over unless noted)

## Problem / goal
On the bike, the owner can only see four metrics at a time on a small watch
face, and there are no training zones. This adds an iPhone app, mounted on the
handlebar, that shows the live ride in real time: power, heart rate, cadence,
speed, distance, time and calories, plus the current **power zone** and **HR
zone**. It can also start a ride on the watch. The watch stays the recorder
and BLE hub. With no phone present, rides record exactly as they do today.

Settings on the phone are a separate spec (`phone-settings`, below).

## Acceptance criteria
**Live snapshot message** (pure, `Shared/LiveRideSnapshot.swift`)
1. AC1: `LiveRideSnapshot` is `Codable` with fields `v` (schema version, 1),
   `sentAt`, `workoutType` (`WorkoutType` raw value), `distanceUnit` (raw
   value), `isPaused`, `elapsedSeconds`, and optional `powerWatts`,
   `heartRateBpm`, `cadenceRpm`, `speedMps`, `distanceMeters`, `activeKcal`,
   `hrZone`, `powerZone` (`ZoneReading`: 1-based `index`, `count`), plus
   `powerZoneStatus` (`system` / `custom` / `ftpPending` / `unavailable`).
   It survives an encode/decode round-trip unchanged. A metric with no reading
   is `nil`, not 0.
2. AC2: `LiveRideSnapshot.decode(_:)` returns `nil` (it doesn't throw) for
   malformed data or any `v` other than 1.
3. AC3: A snapshot with every field set encodes to under 1 KB.

**Phone display state** (pure, `Shared/CompanionRideState.swift`)
4. AC4: The state starts as `.idle`. `mirroringStarted(at:)` moves it to
   `.waiting`, and the first snapshot moves it to `.live(snapshot)`.
5. AC5: `tick(now:)` changes `.live` to `.stale(last)` when more than 3 s have
   passed since the last snapshot was received. The next snapshot returns it
   to `.live`.
6. AC6: The remote session ending or failing gives `.ended(last)`.
   `keepsScreenAwake` is true only in `.waiting`, `.live` and `.stale`.
7. AC7: A snapshot whose `sentAt` is not later than the last applied one is
   ignored (out-of-order delivery).

**Phone formatting** (pure, `Shared/CompanionFormatter.swift`)
8. AC8: Power `"123 W"`, HR `"142 bpm"`, cadence `"85 rpm"`, speed in mph or
   km/h to 1 decimal, distance in mi or km to 2 decimals (both following the
   snapshot's `distanceUnit`), time `h:mm:ss` (`m:ss` under an hour), calories
   as whole kcal. `nil` formats as `"--"`. Zones format as `"Z3"`; power zone
   status `ftpPending` formats as `"FTP pending"`.

**Power zones** (pure, `Shared/PowerZonePlan.swift`, `Shared/BestTwentyMinutePower.swift`, `Shared/PowerZoneContext.swift`)

The phone reads Health and works out the FTP. The watch applies the zones and
reports the live zone, so the zone shown is the zone Health saves.

9. AC9: `PowerZonePlan.status(context:zonesAvailable:)` returns
   `unavailable` if zones aren't available (below watchOS 27). Otherwise it
   returns `system` if the context says Health has preferred cycling power
   zones, `custom(ftp)` if its FTP is at least 50 W, and `ftpPending` in every
   other case, including when the watch has never received a context.
10. AC10: Custom boundaries for FTP *F* are 55/75/90/105/120/150 % of *F*,
    rounded to whole watts: 7 zones, strictly ascending, within HealthKit's
    3–9 zone limit.
11. AC11: `BestTwentyMinutePower.best(samples:)` returns the highest
    time-weighted mean power over any 20-minute window. Watts hold until the
    next sample, and a gap of more than 5 s counts as 0 W. It returns `nil`
    when the samples cover less than 20 minutes. Cases: constant 200 W for
    25 min → 200; 19 min → nil; 25 min at 200 W with a 60 s dropout in the
    middle → less than 200. FTP = 0.95 × best.
12. AC12: `PowerZoneContext` (`v` 1, `hasPreferredPowerZones`, optional
    `ftpWatts`, `computedAt`) survives an encode/decode round-trip unchanged,
    and decoding returns `nil` for malformed data or any other `v`. On the
    watch, `AppSettings.powerZoneContext` stores it as JSON in `UserDefaults`
    key `powerZoneContext`. If the key is absent or doesn't decode, it reads
    as `nil`. No other stored value changes.

**Watch wiring** (`WorkoutManager`, `HealthKitManager`, app delegate)
13. AC13: **Phone:** at launch, each time the app becomes active, and after a
    mirrored ride ends, the phone builds a `PowerZoneContext`. It records
    whether Health has preferred cycling power zones
    (`preferredWorkoutZoneConfiguration(for:)`), and an FTP: Health's
    `cyclingFunctionalThresholdPower` if there is one, otherwise 0.95 × the
    AC11 best from cycling-power samples in cycling workouts from the last 90
    days. It sends the context with WatchConnectivity
    `updateApplicationContext` (latest wins, delivered when the watch app next
    runs). **Watch:** stores each context it receives (AC12). Starting a
    workout uses the stored context and never waits for the phone, so
    watch-only rides use the last FTP sent.
14. AC14: On watchOS 27+, for cycling workouts with status `custom`,
    `setCustomZoneConfiguration` is called with the AC10 boundaries **before**
    `beginCollection`. For `system`, `ftpPending` and `unavailable`, no custom
    configuration is set. DEBUG logs (subsystem `capowhr`, category `zones`)
    record the status and any boundaries.
15. AC15: On watchOS 27+, `workoutBuilder(_:didUpdateWorkoutZone:)` updates
    the current HR zone and power zone on `WorkoutManager`. The next snapshot
    carries them. On older watchOS both stay `nil`.
16. AC16: New Health permissions are requested on the **phone** at first
    launch: read Workouts, Cycling Power and Cycling FTP; share Workouts
    (needed for mirroring and `startWatchApp`). The watch adds only **read**
    access to Cycling Power. It is a hypothesis that HR zone updates arrive on
    the watch without it also reading Resting HR and Date of Birth. Record
    the result in Deviations, and add those types only if they're needed.
17. AC17: After a saveable workout starts, the watch calls
    `startMirroringToCompanionDevice()`. A failure, or no phone, is logged
    (category `companion`) and the ride carries on unchanged. Display-only
    workouts are not mirrored.
18. AC18: While mirrored, the watch sends one snapshot per timer tick (1 Hz),
    plus one immediately on pause and on resume, with
    `sendToRemoteWorkoutSession(data:)`. Send errors are logged and never
    affect recording.
19. AC19: `WorkoutType(workoutConfiguration:)` maps indoor cycling, running,
    walking and rowing to `.indoorCycle`, `.indoorRun`, `.indoorWalk` and
    `.indoorRow`, and anything else to `nil`.
20. AC20: The watch's `WKApplicationDelegate.handle(_ workoutConfiguration:)`
    maps the configuration (AC19). If a type is found and no workout is
    active, it calls `startWorkout(type:connectIfNeeded: true)`, the same path
    as the complication deep link. Otherwise it logs and does nothing.

**iPhone app** (`CaPowHr/`)
21. AC21: At launch the app sets `workoutSessionMirroringStartHandler`, so a
    mirrored session reaches it even when the system launches it in the
    background. Incoming data is decoded (AC2) and fed to
    `CompanionRideState`.
22. AC22: The start screen shows four buttons, Ride, Run, Walk and Row. Each
    calls `HKHealthStore.startWatchApp(toHandle:)` with an indoor
    configuration of that type. On error the phone shows "Couldn't reach the
    watch" with the system's error message.
23. AC23: The ride screen layout: a large hero row with power for Ride and
    Row, or speed for Run and Walk, with its zone colour band (power zone, or
    "FTP pending"); a large HR with its HR zone; then a grid of time, cadence,
    speed (or power), distance and calories. `.stale` dims the values and
    shows "Waiting for watch…". `.ended` shows the last values and "Ride
    ended".
24. AC24: `isIdleTimerDisabled` follows `keepsScreenAwake` (AC6) and is
    cleared when the app goes to the background.
25. AC25: DEBUG launch argument `-companionDemo 1` feeds a canned 60 s
    snapshot sequence into `CompanionRideState`, without a watch. The
    sequence covers live, a 5 s gap (stale), a pause, Run-type snapshots and
    the end of the ride, so the layout can be checked and screenshotted in
    the simulator.

**Simulator automation** (DEBUG only; nobody taps except the one-time Health prompts)

Codex runs one script, and its logs and screenshots land in `docs/diag/`, so
Claude can check the results before asking the owner to lock or decide
anything.

29. AC29: The iPhone's DEBUG launch argument `-autoStartWatch <type raw>` (for
    example `indoorCycle`) calls `startWatchApp(toHandle:)` for that type 3 s
    after launch, at most once per launch. This tests AC20 and AC22 without
    tapping.
30. AC30: The iPhone's DEBUG launch argument `-zoneContextFTP <watts>` sends
    a `PowerZoneContext` with that FTP and `hasPreferredPowerZones = false`
    instead of reading Health (0 means no FTP). This tests AC14 (custom
    zones) and the "FTP pending" path in the simulator, which has no ride
    history.
31. AC31: A new iOS UI test target, `CaPowHr iOS UITests` (XCUITest), launches
    the iPhone app with `-companionDemo 1`. It checks, through accessibility
    identifiers, the hero power value and power zone, the HR value and HR
    zone, the "Waiting for watch…" banner during the demo's gap, the speed
    hero for the Run snapshots, and "Ride ended". It attaches a screenshot of
    each state. It runs under `VERIFY_UI=1 scripts/verify.sh`.
32. AC32: `scripts/sim-companion.sh <scenario>` uses a paired iPhone + watch
    simulator chosen by UDID (it pairs them with `xcrun simctl pair` if they
    aren't paired yet, and **never erases** them). It installs both apps,
    streams both devices' `capowhr` logs to
    `docs/diag/ios-companion-<scenario>.log`, saves screenshots of both
    screens every 30 s and at the end
    (`docs/diag/ios-companion/<scenario>-<device>-<t>.png`), and exits when
    the watch logs `finishWorkout` or after a timeout. Scenarios: `demo`
    (iPhone only, `-companionDemo 1`), `ride` (watch scripted ride
    `-virtualBikeWatts 150 -autoRideSeconds 180`, plus `-zoneContextFTP 200`
    on the iPhone), and `phone-start` (iPhone `-autoStartWatch indoorCycle`;
    the watch picks up the virtual bike, and the ride ends via
    `-autoRideSeconds`). It first checks whether `xcrun simctl privacy` can
    grant Health access and uses it if so. If not, it stops once with "Allow
    Health on <device>" for the owner, then carries on.

33. AC33 (added 2026-12-08, owner request): in **DEBUG simulator builds
    only** (`#if DEBUG && targetEnvironment(simulator)`), the watch sends
    each 1 Hz snapshot, and an "ended" message when the ride stops, over
    WatchConnectivity instead of the mirrored session. The phone treats them
    like mirrored data: the first snapshot starts the ride screen, and the
    "ended" message ends it. A `ride` or `phone-start` run then shows the
    phone screen live, stale, paused and ended in the simulator. The
    mirroring call itself still needs real devices (AC27). Device builds don't
    compile this code.

**Zone colours and graphs** (added 2026-12-09, owner request; pure parts in
`Shared/ZonePalette.swift`, `Shared/RideHistory.swift`; tests in
`CaPowHr Watch AppTests/IOSCompanionChartTests.swift`)

34. AC34: Heart-rate and power zones use separate colour scales, each picked
    only by its own zone index. HR (5 zones, matching Apple Fitness, confirmed
    from the owner's Fitness screenshot): Z1 blue, Z2 cyan, Z3 lime, Z4
    orange, Z5 pink. Power (7 zones): Z1 gray, Z2 blue,
    Z3 green, Z4 yellow, Z5 orange, Z6 red, Z7 purple. No zone → gray. An
    index outside the scale clamps to its nearest end.
35. AC35: `RideHistory` keeps power and HR chart points (elapsed seconds,
    value, zone) from each applied snapshot. A missing value adds no point
    to that series. Paused snapshots and a repeated elapsed time add nothing.
    An elapsed time lower than the last one (a new ride) clears both series
    first. Points more than 10 minutes older than the newest are dropped.
    `segments` splits a series wherever consecutive points are more than 5 s
    apart, so a dropout draws as a gap. `CompanionRideState` updates its
    history only for snapshots it applies (AC7), and clears it when mirroring
    starts.
36. AC36: On the ride screen, the hero power and the HR each show a line
    graph of the last 10 minutes in place of the zone bar. Each part of the
    line is coloured by that sample's zone (AC34), with a break wherever
    there's a gap. The zone label ("Z3", "FTP pending") stays as text beside
    the value. The speed hero for Run and Walk has no graph. (Checked in the
    simulator screenshots and AC31.)

**End-to-end**
26. AC26 (simulator, Codex): `scripts/sim-companion.sh ride` and
    `phone-start` each log `mirroring started` and about 180 sent snapshots
    on the watch, about 180 received on the phone, and power zone status
    `custom` with the AC10 boundaries for FTP 200. HR zone updates are
    logged if the simulator produces any. If the simulator can't mirror,
    record that in the logs and in Deviations; AC27 then carries this
    check.
27. AC27 (manual, owner's S12 + iPhone 14 Pro + Bike+/Grupetto, HR Source =
    Apple Watch): a ride started from the phone shows every metric on the
    phone with about 2 s lag or less, an HR zone, a power zone or "FTP
    pending", and the screen stays on. The watch saves the workout exactly as
    before (calories per `calorie-fix`). On watchOS 27, the saved workout has
    zone data in Health.
28. AC28 (manual): with the phone's Bluetooth off, a ride started on the watch
    records and saves exactly as today.

## Out of scope
- **Settings on the phone** (ride settings, screen layouts, trusted devices;
  both devices editable, last change wins): separate spec `phone-settings`,
  after this ships. Strava stays on the watch.
- Pause, resume or end from the phone. The phone can start a ride, nothing
  more.
- The phone as a BLE heart-rate monitor for the bike; zones in Grupetto;
  any Grupetto change; the phone as BLE hub.
- Mirroring display-only workouts (HealthKit write denied).
- Manual FTP or zone entry anywhere.
- Updating the FTP without the phone. A watch-only ride uses the last
  context the phone sent.
- Power zones for rowing, even though rowers report power (cycling only, as
  HealthKit defines cycling power zones). HR zones apply to every type.
- App Store packaging, iPad, Live Activities, phone-side Health writes.

## Design
- **Affected files:**
  - New, `Shared/` (both targets): `LiveRideSnapshot.swift`,
    `CompanionRideState.swift`, `CompanionFormatter.swift`,
    `PowerZoneContext.swift`, `PowerZonePlan.swift`,
    `BestTwentyMinutePower.swift`. `Shared/` must be
    a member of the iOS target, and the watch test target must see these
    files so they can be unit tested. There are no iOS unit tests.
  - New, watch: `CompanionSender.swift` (mirroring and the 1 Hz send;
    thin), `ZoneContextReceiver.swift` (WatchConnectivity receive; thin),
    `AppDelegate.swift` (`WKApplicationDelegate`).
  - Changed, watch: `HealthKitManager.swift` (read types, custom zones,
    zone-update delegate, mirroring hooks), `WorkoutManager.swift` (zones
    state, send on tick/pause/resume, start-from-config entry),
    `CaPowHrApp.swift` (`@WKApplicationDelegateAdaptor`), `AppSettings.swift`
    (`powerZoneContext`).
  - New, iOS: app entry, `CompanionSession.swift` (mirroring handler and
    HealthKit authorization), `ZoneContextPublisher.swift` (Health reads,
    FTP, WatchConnectivity send), `StartView`, `RideView`, demo feed (DEBUG).
  - Docs: `decisions.md`, `CLAUDE.md`, `ARCHITECTURE.md`, `STATE.md`.
- **Data / model changes:** new UserDefaults key `powerZoneContext` (JSON,
  watch). No existing key or raw value changes. Both messages are versioned
  JSON; the snapshot is never stored. Saved workouts gain HealthKit zone data
  on watchOS 27+ (calculated by the system from the samples CaPowHr already
  writes). Health permissions are listed in AC16; confirm the minimum set on
  the device.
- **WatchConnectivity returns** (removed 2026-09-03), for one message:
  phone→watch `PowerZoneContext` via application context. `phone-settings`
  will reuse this channel. Health permissions are granted per app, so the
  phone's approvals don't cover the watch app; that's why the watch still
  needs its own Cycling Power read.
- **Availability:** mirroring needs watchOS 10 / iOS 17; zones need watchOS
  27 / iOS 27, gated with `#available`. Watch minimum stays 11.5. iOS
  minimum: the lowest Xcode 27 allows, 17 or above.
- **API note:** the brief's `zoneConfiguration(for:)` is
  `HKHealthStore.preferredWorkoutZoneConfiguration(for:)` in Apple's docs.
  Zone property names on `HKLiveWorkoutZoneUpdate` are confirmed at build
  time.
- **Edge cases:** no phone or phone out of range (AC17, AC28); phone
  backgrounded or locked mid-ride (data resumes when it's frontmost again;
  check in AC27, record the result); bike drops (the watch already reports
  `nil` after 5 s, and the phone shows `--`); paused (snapshot `isPaused`, a
  "Paused" banner on the phone); phone starts a ride while one is active
  (ignored, AC20); phone start when Health write is denied (the watch shows
  its usual alert, which needs a tap on the watch; not mirrored); watchOS
  below 27 (no zones; power status `unavailable`); km vs mi (AC8); every
  workout type (AC19, AC23); auto-save vs ask (unchanged, decided on the
  watch).
- **Risk paths touched (from `CLAUDE.md`):** `HealthKitManager.swift` (new
  read type, zone data saved with workouts); `AppSettings.swift` (new key);
  WatchConnectivity (new device contract);
  `WorkoutManager.swift`; `CaPowHr/Info.plist` and `CaPowHr Watch App`
  Info.plist (Health usage strings); iOS `*.entitlements` (HealthKit);
  `CaPowHr.xcodeproj/` (iOS target becomes a real app; Codex/owner in Xcode
  only); `scripts/verify.sh` (adds the iOS build and iOS UI tests);
  `scripts/sim-companion.sh` (new).

## Plan
- [x] 1. Write failing tests for AC1–AC12 and AC19 in
      `CaPowHr Watch AppTests/IOSCompanionTests.swift`, with minimal stubs so
      they compile, and push them red (noted in Deviations). Codex runs them
      and pushes `docs/diag/ios-companion-red.log`. Claude checks the log
      against the `CLAUDE.md` test-locking rules: the build passed, every
      pre-existing test passed, each new test failed or passed exactly as
      predicted, and nothing is left uncommitted. Only then does the owner
      get the lock request: a plain-English rule per test, which tests pass
      on stubs, and the commands.
- [x] 2. **Codex (Xcode):** make the iOS target a real app (HealthKit
      capability, Health usage strings, deployment target, `Shared/`
      membership, watch app embedded); add the iOS build to
      `scripts/verify.sh`. Report every changed file with its diff.
- [x] 3. `LiveRideSnapshot` + `CompanionFormatter` (AC1–AC3, AC8).
- [x] 4. `CompanionRideState` (AC4–AC7).
- [x] 5. `PowerZonePlan`, `BestTwentyMinutePower`, `PowerZoneContext` + `AppSettings.powerZoneContext` (AC9–AC12).
- [x] 6. Watch: start from configuration (AC19, AC20).
- [x] 7. Watch: receive and store the zone context, custom zones, zone updates, Cycling Power read (AC13–AC16).
- [x] 8. Watch: mirroring and 1 Hz send (AC17, AC18).
- [x] 9. iOS: Health permissions, FTP and context publishing (AC13, AC16).
- [x] 10. iOS: mirroring handler, start screen, ride screen, idle timer, demo feed (AC21–AC25).
- [x] 11. DEBUG hooks `-autoStartWatch`, `-zoneContextFTP` (AC29, AC30); `scripts/sim-companion.sh` (AC32).
- [x] 12. Codex (Xcode): add the `CaPowHr iOS UITests` target; Claude writes the tests (AC31).
- [x] 13. Codex: run `sim-companion.sh` (`demo`, `ride`, `phone-start`) and `VERIFY_UI=1 scripts/verify.sh`; push logs and screenshots. Claude checks them (AC26, AC31).
- [x] 13b. Simulator stand-in for mirroring (AC33): verified on the primary pair.
- [x] 13c. Zone colours and graphs (AC34–AC36): red run validated (`7b423aa`), tests locked (`219b061`), implemented and green.
- [x] 14. Owner: device rides (AC27, AC28), 2026-12-10.
- [x] 15. Docs: a `decisions.md` entry reversing 2026-09-03 (watch-only) for
      this fork (and WatchConnectivity coming back); update the `CLAUDE.md` boundary ("no code in the iOS
      target") and the `ARCHITECTURE.md` targets, data flow and persistence
      tables.

## Deviations
- Workflow: the tests and stubs are pushed while red (Claude has no Xcode;
  Codex runs them). Stub bodies are marked `STUB (red phase)`.
- AC12's storage tests use `AppSettings.powerZoneContext(in:)` /
  `setPowerZoneContext(_:in:)` with a throwaway `UserDefaults` suite. The
  `AppSettings.powerZoneContext` property wraps them with `.standard`.
- Red run (`docs/diag/ios-companion-red.log`, commit 6f459c3): build passed,
  all 41 pre-existing tests passed, and `IOSCompanionTests` gave 26 failures
  and 7 passes, exactly as predicted. The iOS `CaPowHr` target compiled no
  Swift in that build (it only copies and signs), so `Shared/` hasn't been
  built for iOS yet. Plan task 2 must add the iOS target's sources and an iOS
  build to `verify.sh`.
- `CLAUDE.md`'s iOS-target boundary was updated with plan task 2 instead of
  waiting for task 15, so Codex and Claude follow the new rule from the start.
  Task 2 also adds a placeholder iOS `@main`, and the iOS build step in
  `verify.sh` doesn't block the watch unit tests when it fails.
- Green run (`docs/diag/ios-companion-green.log`, commit 474c25b): watch
  build, iOS build and all 74 unit tests passed. Codex added the iOS target's
  Sources and Frameworks phases, HealthKit (`CaPowHr/CaPowHr.entitlements`),
  the two Health usage strings, and iOS 18.0 as the deployment target. The
  iOS build compiled every `Shared/` file. `verify.sh`'s summary said
  "73 passed": one result line was split by an interleaved xcodebuild line
  (the same as in the red run), so the counter missed it. The pass/fail
  result comes from the exit code and is right; only the count is off.
- Watch wiring (tasks 6–8, written before any build): `AppDelegate`
  (`WKApplicationDelegate`) now owns `WorkoutManager` instead of the app's
  `@StateObject`, so a start request from the phone reaches it even when no
  view has appeared yet. It also starts `ZoneContextReceiver`.
- Apple's zone how-to article reads `newZoneDuration` / `group` on
  `HKLiveWorkoutZoneUpdate`, but the symbol reference lists
  `currentZoneDuration` / `zoneGroup` (both optional). The code follows the
  symbol reference. `HKWorkoutZone.index` is zero-based, so the watch adds 1.
- Snapshot rules not spelled out in the ACs: power, cadence and speed are nil
  when their sensor has never reported or has been stale for 5 s. Heart rate
  is nil at 0 bpm. Cadence for Row is stroke rate; speed for Row is nil. The
  power zone is sent only when the status is `system` or `custom`. Power-zone
  status is `unavailable` for anything but cycling.
- `CLAUDE.md`'s framework list now includes WatchConnectivity (approved with
  this spec's design).
- Watch-only sim ride (`docs/diag/ios-companion-watch-sim.log`, commit
  f16bf2d): verify passed (74 tests). On the 60 s scripted ride the watch
  logged `power zone status: ftpPending` and `mirroring started`, then
  "Remote device is unreachable" on every 1 s send (the iPhone app was still
  a placeholder). The ride saved normally (9.24 kcal). The zone API names
  compiled.
- iPhone app (tasks 9–10, written before any build): Apple's current API is
  `HKHealthStore.startWatchApp(with:completion:)`, not
  `startWatchApp(toHandle:)` as AC22/AC29 say. Mirrored-session delegate
  callbacks arrive on a background queue, so the phone hops to the main
  thread. The ended screen has a Done button that returns to the start
  screen. `-zoneContextFTP` skips the Health reads entirely.
- Scripted ride (calorie-fix AC23 tooling, DEBUG only): if a workout is
  already active when the scripted start fires, it now schedules the pause
  and stop anyway instead of doing nothing. `phone-start` relies on this to
  end a ride the phone started.
- AC31 (iOS UI tests) is written after the screens, not before, so it has
  no red phase. The tests are in `CaPowHr iOS UITests/CompanionUITests.swift`
  (folder-synced; Codex creates the target in Xcode), and they're locked
  after their first validated run. Two app changes support them: the DEBUG
  launch argument `-skipHealthAuthorization 1` skips the Health sheet, which
  would cover the app, and each graph is a single accessibility element. The
  demo's gap is now 8 s (stale ~24–29 s) so the tests can catch it; the
  pause, Run and end move to 33–38 s, 43–56 s and 60 s.
- `verify.sh` test counts now come from each step's `.xcresult` bundle
  (`xcresulttool`), so an interleaved log line can't drop a test from the
  count. If the bundle can't be read, the old log count is used and marked
  "(from log)". `VERIFY_UI=1` also runs the iOS UI tests on the primary
  iPhone.
- Phone verify run (`docs/diag/ios-companion-phone-verify.log`, commit
  1080f88): watch build, iOS build and 74 tests passed. All three simulator
  scenarios stopped at install: the iOS `Info.plist` still had
  `ITSWatchOnlyContainer` / `LSApplicationLaunchProhibited` (the old empty
  shell), and the watch target has `WKWatchOnly = YES`. The fix is to make
  the pair a real companion: the iOS plist loses both keys (and gains a
  launch screen and scene manifest). The watch target drops `WKWatchOnly`
  and sets `WKRunsIndependentlyOfCompanionApp = YES`, so the watch still
  works with no phone (AC28), and
  `WKCompanionAppBundleIdentifier = com.anishp55.CaPowHr`. This reverses the
  watch-only packaging from 2026-09-03; record it in `decisions.md` (task 15).
- Simulator runs after the pairing fix (commit 12c0723, logs and PNGs in
  `docs/diag/`):
  - **demo (AC25): passed.** The screens show 215 W / Z3, 142 bpm / Z2, the
    Paused banner, and "Ride ended" with Done.
  - **Zone context (AC13 phone→watch, AC30): passed.** The phone sent FTP 200,
    the watch stored it, and the watch set custom zones
    `[110, 150, 180, 210, 240, 300]` before collection (AC14).
  - **Start from phone (AC20, AC22, AC29): passed.** `startWatchApp`
    succeeded and the watch logged `start request: indoorCycle`. The ride ran
    and saved through the scripted stop.
  - **Mirroring (AC26): can't be tested in the simulator.** The watch's
    `startMirroringToCompanionDevice` succeeds, but every send fails with
    "Remote device is unreachable" and the phone's
    `workoutSessionMirroringStartHandler` never fires. Apple's own mirroring
    sample behaves the same on paired simulators (Apple Developer Forums
    thread 765469; feedback FB12328242, FB14310200). AC27 (real devices)
    carries the mirroring check.
  - **ride timed out** because the watch sat on the Health Access prompt (no
    one tapped it), so the scripted ride never started. The phone-start ride
    saved `activeEnergyKcal=-1`, the same missing-read-permission sign as
    calorie-fix AC24: an untouched prompt, not a code change.
- Mirroring now starts only once the watch session reports `.running`.
  Apple forum reports (thread 804276) say a request made earlier can fail on
  real devices.
- AC34–AC36 (owner request, 2026-12-09, after the device test showed HR Z2
  green on the phone but cyan in Apple Fitness): separate HR and power
  colour scales, and line graphs in place of the zone bars. The tests in
  `IOSCompanionChartTests.swift` and their stubs are pushed red, like task 1.
  The graphs are drawn with SwiftUI shapes, so no new framework is needed.
- AC36 implementation: the graph's x axis fills from the ride's first point
  across 10 minutes, then scrolls. The y axis fits the visible values with
  a little padding (at least ±5). Same-colour stretches are drawn as one
  line, joined to the next colour. The zone label moved beside the big
  value, in its zone's colour. The demo feed now sweeps power across
  several zones (FTP 200) and HR across zones 1–2 instead of holding
  215 W / 142 bpm, so the graphs show colour changes.
- AC11 adds two cases the AC text doesn't list: a gap of exactly 5 s still
  holds the watts (the limit is "more than 5 s"), and the best window is found
  inside a longer ride whatever the input order.
- AC26 on the primary iPhone 13 and Series 12 pair (iOS and watchOS 27.2,
  build `9a65deb`): the Watch stored FTP 200 and applied custom zones in both
  rides. The iPhone start request reached the Watch, and both workouts saved
  (28.06 and 30.00 kcal). The Watch logged that mirroring started, then every
  send failed with `Remote device is unreachable` (188 failures in the
  Watch-started ride and 201 in the phone-started ride). The iPhone logged no
  mirrored session or snapshots. `docs/diag/ios-companion-primary-live.log`
  contains the original runs recovered from simulator history. The Watch app
  needed a relaunch with the same test arguments in the first run because the
  phone's zone update had already woken it.
- AC33 passed on the primary iPhone 13 and Series 12 pair at `cf74a10`. The
  stand-in delivered 188 receive events for the Watch-started ride and 202 for
  the phone-started ride. Both delivered the end event, with no unreachable
  events. The iPhone showed live 150 W, Z3 at FTP 200, an advancing timer, and
  “Ride ended.” It displayed simulated BPM while the HR zone stayed blank.
  The native HealthKit receiver logged zero sessions in both runs.
- On a phone-started ride at `bf62f8c`, the owner confirmed that the iPhone
  14 Pro received live metrics, including heart rate, from the Series 12 and
  that Apple Fitness saved heart-rate samples. The iPhone companion showed
  HR Zone 2 in green where Apple Fitness showed cyan. The owner deferred
  the watch-started HR check and the Zone 2 threshold investigation.
  See [hardware test notes](../diag/ios-companion-hr-bisect.md).
- AC27/AC28 device rides (owner, 2026-12-10, iPhone 14 Pro + Series 12 +
  Bike+/Grupetto, branch `feature/ios-companion` with calorie-fix merged):
  - AC28: a ride started on the watch with the phone unreachable (3:05,
    7:48–7:51 pm) recorded and saved: HR avg 102 (90–108), power ~73–75 W,
    12.5 kcal (power formula ≈ 12), 1.10 km. It synced to the phone once
    the phone reconnected.
  - Watch-started mirroring (the case deferred on 2026-12-09): with the phone
    app closed, a ride started on the watch was already live on the phone when
    the owner opened the app, so iOS launched the companion in the background
    through `workoutSessionMirroringStartHandler`.
  - Mid-ride disconnect: turning the phone's Bluetooth off in **Control
    Center** did not cut the link (it carried on over Wi‑Fi, and Control
    Center keeps Apple Watch connected). Turning both off in the Settings app
    did: the phone showed the stale banner, and went back to live when they
    were turned back on. The saved workout (4:29, 7:57–8:01 pm) has HR and
    power for every minute, including the disconnected stretch: HR avg 100
    (83–110), power ~69–72 W, 18.3 kcal (power formula ≈ 18.7), 1.64 km.
  - Zone data in Health (AC27's watchOS 27 clause): confirmed in Fitness on
    an hour-long ride the same evening (8:05–9:05 pm, 90 W average). It shows
    seven power zones with boundaries 50 / 68 / 82 / 96 / 110 / 137 W, which
    are the AC10 cut points for an FTP of about 91 W, so the watch applied the
    phone's custom zones.
  - Owner observation, carried to `phone-controls`: the phone's power zone
    colour and label can disagree with the displayed watts (90 W shown as Z3
    or Z5). Each graph point pairs the live watts with the last zone HealthKit
    reported, which trails the watts; with FTP 91 W, 90 W sits within about
    7 W of both Z4 boundaries. Proposed fix: colour from the watts on the
    phone using the same boundaries. Not a defect against any AC here.
  - The best-20-minute FTP fallback (AC13) gave about 91 W from easy rides,
    which squeezes the zones low. Working as specified; the owner can set an
    FTP in Health, which takes priority.
- AC16 hypothesis: HR zone updates arrive on the watch **without** reading
  Resting HR or Date of Birth. The watch reads only Heart Rate, Active and
  Basal Energy, and Cycling Power, and the phone showed live HR zones on
  device (2026-12-09 and 2026-12-10). Those types were not added.
- AC17, AC18 and AC20 say failures and ignored start requests "are logged".
  These logs (`CompanionDebugLog`, `PhoneLog`) are DEBUG-only, like AC14's,
  so Release builds log nothing. Accepted: they exist for simulator and
  Xcode-run diagnosis.
- AC24 / AC27 "screen stays on": on the hour-long ride (2026-12-10, 8:05–9:05
  pm) the owner left the phone on the ride screen untouched, and the screen
  stayed on throughout. Clearing the setting in the background has no test or
  device check; it rests on the `scenePhase` handler in `PhoneViews.swift`.
- AC27 items not measured on device: the lag (the live screen looked
  current, but no timing was taken) and the phone backgrounded or locked
  mid-ride. Carried to `phone-controls` testing.
- Stale comments, left so the verified fingerprint doesn't change:
  `CompanionDemoFeed.swift` and the locked `CompanionUITests.swift` say
  "5 s gap"; the demo gap is 8 s (21–28 s).
- Final gate (`docs/diag/ios-companion-ship-verify.log`): Codex ran
  `VERIFY_UI=1 scripts/verify.sh` at `3f2d5da`, the merged calorie-fix +
  companion code: 86 unit, 3 watch UI and 2 iOS UI tests passed, and both
  Release builds succeeded, with a clean tree. Later commits change only
  docs and logs; `scripts/verify.sh --fingerprint` at the PR's HEAD gives
  the same `36c21949…` as that run. Claude can't run `verify.sh` (no
  Xcode), so the PR's evidence is that run plus the matching fingerprint,
  not a run at HEAD.

