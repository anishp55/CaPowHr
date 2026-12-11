> **Superseded.** PR #1 (`feature/ios-companion` → `main`) was closed unmerged on
> 2026-12-10 when the fork moved to the `dev` branch model. Kept as the record
> of the review; the work reaches `main` in smaller app-only PRs.

## Summary
One PR carries two finished features from this fork: **calorie-fix** (merged into
the companion branch at `1eb7cc5`) and the **iPhone companion**.

**iPhone companion** (spec: `docs/specs/ios-companion.md`)
- The `CaPowHr` iOS target becomes a real companion app instead of an empty
  watch-only container (AC21–AC25, decision 2026-12-10). The watch app now runs
  independently of it (`WKRunsIndependentlyOfCompanionApp`), so the watch works
  with no phone (AC28, confirmed on device).
- **Live ride on the phone:** once the watch session is running, it mirrors to
  the phone and sends a `LiveRideSnapshot` once a second (AC1–AC3, AC17, AC18).
  The phone shows a "Power + zones" ride screen with live, stale (more than 3 s
  without data), paused and ended states, and keeps the screen awake while live
  (AC4–AC8, AC23, AC24).
- **Start from the phone:** Ride / Run / Walk / Row buttons start the watch app
  through `startWatchApp(with:)`; the watch handles the configuration and starts
  an indoor workout (AC19, AC20, AC22).
- **Power zones:** the phone reads Health (preferred zones, FTP, or 95 % of the
  best 20 minutes over 90 days) and sends a `PowerZoneContext` to the watch over
  WatchConnectivity (AC9–AC13). On watchOS 27 the watch applies custom power
  zones at 55/75/90/105/120/150 % of FTP and reports live HR and power zones
  (AC10, AC14, AC15). New Health permissions are asked on the phone; the watch
  also gets Cycling Power read access (AC16).
- **Zone colours and graphs:** separate HR (Apple Fitness colours) and power
  colour scales; line graphs of power and HR over the last 10 minutes replace
  the zone bars (AC34–AC36).
- **Testing tools (DEBUG only):** a demo feed, `-autoStartWatch`,
  `-zoneContextFTP`, `scripts/sim-companion.sh`, and a WatchConnectivity
  stand-in for mirroring in simulators, where Apple's mirroring never works
  (AC25, AC29, AC30, AC32, AC33). `VirtualBike.swift` is compiled only in DEBUG.
- **Tooling:** `scripts/verify.sh` builds the iOS app, counts tests from the
  `.xcresult` bundles, and with `VERIFY_UI=1` runs the new iOS UI tests (AC31);
  `scripts/sim-pair.env` pins the primary simulator pair.

**calorie-fix** (spec: `docs/specs/calorie-fix.md`, status done)
- New Calorie Source **Power**, the default when unset: on cycling workouts the
  first power reading takes calories from Apple and books watts × s ÷ 1004
  (AC1–AC17). Apple Watch and Equipment choices are kept.
- The watch requests read access to Active/Basal Energy, without which Apple's
  estimate saved 0 kcal (AC24). DEBUG virtual bike and scripted ride (AC18–AC20,
  AC23).

**Workflow docs:** `AGENTS.md` (new, rules for Codex and other non-Claude
agents); `CLAUDE.md` gains the cross-machine workflow section, the iOS target
boundary, the primary simulator pair, a new lesson on simulator mirroring, and
an updated calories lesson.

**Fork setup** (`3b2de70`): owner signing team, `com.anishp55.*` bundle IDs and
App Group `group.com.anishp55.CaPowHr`.

## Deviations from spec
### ios-companion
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

### calorie-fix
- Workflow: the tests and stubs are pushed while red. Claude writes them in a
  cloud session with no Xcode; Codex runs verify on the owner's Mac. The
  owner locks `CalorieFixTests.swift` after reviewing Codex's red run; the
  lock line is committed on its own (it has no Swift, so the pre-commit
  hook doesn't run verify).
- AC23 (scripted ride) was added after the tests were locked, at the owner's
  request, so the simulator check needs no tapping. It's debug-only tooling with
  no unit tests; AC21 running unattended is its verification.
- AC21 passed in the watchOS 27.2 simulator (`docs/diag/calorie-fix-sim.log`).
  Saved 28.07 kcal (target 26.9) and 18.59 kcal (target 17.9), both in range.
  The overshoot is timing, not maths: the simulator's timers fired late, so the
  rides were 187.9 s and ~125 s of pedalling, and 150 W × those times ÷ 1004
  gives exactly the saved values. No energy was written during the pause, and
  the final interval was written before the save (AC14, AC15).
- AC24 saved both 150 W scripted rides with Calories set to Apple Watch on
  CaPowHr Part A (watchOS 27.2). Before the pull, HealthKit returned no saved
  active-energy statistic (`activeEnergyKcal=-1`). After the owner granted
  Active Energy and Basal Energy read access, HealthKit returned 23.44 kcal.
  The same simulator and app data were used for both rides. Verification
  restarted the simulator, so the second capture was appended to the first.
  Evidence is in `docs/diag/calorie-fix-ac24-sim.log`.
  Conclusion: the missing read permission is why 3.0 saved 0 kcal under Apple
  Watch (and likely why 2.2.1's Apple samples were near zero). The simulated
  value itself isn't meaningful; a real ride with Calories = Apple Watch would
  show what Apple's estimate gives for indoor cycling. Follow-up for the owner:
  AC3's Apple Watch copy ("Can read near zero on an indoor bike") is locked in
  `CalorieFixTests` and may now be too negative; revisit after a real Apple
  Watch ride (changing it needs the test unlocked).
- AC22 passed on the owner's S12 with Grupetto (2026-12-08), checked against
  Health's cycling-power samples rather than Grupetto's kJ readout (same
  measurement): 19.6 min at 79.4 W saved 92.0 kcal vs 93.0 expected (−1%);
  11.3 min at 80.0 W saved 54.3 vs 54.2. Active and total calories were saved,
  and the Move ring went up on save. A 2-min test ride saved 4.6 vs 7.0
  "expected": power only covered part of it, so averaging overstated it.
- AC16 (display-only writes nothing) and AC17 (power ownership for cycling
  only; rower and treadmill unchanged) have no test and no recorded run; the
  owner has only a bike. The owner accepted them on code inspection
  (2026-12-10, ios-companion review): `WorkoutManager.resetEnergyTracking()`
  allows power ownership only when Calorie Source is Power **and** the
  workout is indoor cycling, and the power-energy path is skipped when
  `isDisplayOnlyMode`. Tests can be added with a later feature.
- `VirtualBike.swift` (configs and drivers) is now compiled only in DEBUG
  builds (ios-companion, commit 4364769), not just the drivers as the Design
  says. `ScriptedRideConfig` has no unit test; the AC21 unattended runs
  exercise it.

## Verification evidence
Verbatim from `docs/diag/ios-companion-ship-verify.log` (Codex, owner's Mac).
Claude has no Xcode, so this run is at `3f2d5da`, not this PR's HEAD. Every
later commit changes only docs and logs, and `scripts/verify.sh --fingerprint`
at HEAD gives `36c21949a6144db2734807757a1ec9b2a8b2451b`, the same as the run.
```
=== VERIFY SUMMARY ===
finished: 2026-12-10 21:44:45 EST
commit: 3f2d5da (feature/ios-companion)
fingerprint: 36c21949a6144db2734807757a1ec9b2a8b2451b
build+typecheck: PASS (10s)
ios build: PASS (6s)
lint: SKIP (no linter configured)
unit tests: PASS (56s) — 86 passed, 0 failed
ui tests: PASS (175s) — 3 passed, 0 failed
ios ui tests: PASS (149s) — 2 passed, 0 failed
RESULT: PASS
```
```
=== Release builds ===
CaPowHr Watch App — generic watchOS Simulator: PASS (** BUILD SUCCEEDED **)
CaPowHr — generic iOS Simulator: PASS (** BUILD SUCCEEDED **)

=== git status after the run ===
On branch feature/ios-companion
Your branch is up to date with 'origin/feature/ios-companion'.

nothing to commit, working tree clean
```

## Tests
- Added (all locked in `.claude/test-lock` by the owner; the unit-test files
  after validated red runs, the UI tests after their first validated run):
  - `CaPowHr Watch AppTests/CalorieFixTests.swift` (calorie-fix)
  - `CaPowHr Watch AppTests/IOSCompanionTests.swift`: 33 tests (AC1–AC12, AC19)
  - `CaPowHr Watch AppTests/IOSCompanionChartTests.swift`: 12 tests (AC34, AC35)
  - `CaPowHr iOS UITests/CompanionUITests.swift`: 2 tests (AC22, AC23, AC25, AC31, AC36), new target
- Changed assertions: none. Pre-existing suites are untouched.
- Manual / simulator ACs: AC26 (simulator logs, `docs/diag/`), AC27 and AC28
  (owner's devices, 2026-12-10, see Deviations).

## ⚠️ Human eyeball
- `CaPowHr.xcodeproj/project.pbxproj`: new iOS app settings (iOS 18.0,
  entitlements, Health usage strings), iOS UI-test target; watch app
  `WKWatchOnly` NO, `WKRunsIndependentlyOfCompanionApp` YES,
  `WKCompanionAppBundleIdentifier`; the watch's Health read usage text now
  mentions energy and cycling power; **fork bundle IDs `com.anishp55.*` and team
  `5PR69DX6MH`** replacing upstream's (from `3b2de70`). Merging puts the fork's
  identity on `main`.
- `CaPowHr.xcodeproj/xcshareddata/xcschemes/CaPowHr.xcscheme`: iOS UI tests in the Test action.
- `CaPowHr/Info.plist`: drops `ITSWatchOnlyContainer` and
  `LSApplicationLaunchProhibited`; adds a scene manifest and launch screen.
- `CaPowHr/CaPowHr.entitlements` (new): HealthKit.
- `CaPowHr Watch App/CaPowHr.entitlements`, `CaPowHrComplications/CaPowHrComplications.entitlements`,
  `CaPowHrComplications/CaPowHrComplicationsBundle.swift`: App Group renamed to
  `group.com.anishp55.CaPowHr`. The complication's stored `lastWorkoutType`
  under the old group doesn't carry over (a different app ID anyway).
- `CaPowHr Watch App/AppSettings.swift`: `appGroupIdentifier` renamed to the fork's App Group; new UserDefaults keys
  `powerZoneContext` (JSON) and Calorie Source raw value `"power"` (default when unset).
- `CaPowHr Watch App/HealthKitManager.swift`: Cycling Power and Active/Basal
  Energy reads; power-based energy samples (final write ordered before `endWorkoutCollection`); custom
  power zones; mirroring. `discardWorkout` (deletes user data) now also clears
  the mirroring flags; what it deletes is unchanged.
- `CaPowHr Watch App/WorkoutManager.swift`: energy ownership, zones, snapshots.
  `HeartRateSource` raw values unchanged.
- `scripts/verify.sh`, `scripts/sim-companion.sh` (new), `scripts/sim-pair.env` (new): workflow tooling.
- `.claude/test-lock`: four new locked test globs (owner's locks).

## Known issue (found in review, not fixed here)
After HealthKit reports the mirroring link disconnected
(`HealthKitManager.workoutSession(_:didDisconnectFromRemoteDeviceWithError:)`
sets `isMirroring = false`), nothing restarts mirroring, so the phone stays
stale for the rest of that ride. Recording on the watch is unaffected. In the
device test the phone recovered after Bluetooth and Wi-Fi came back, so that
callback apparently didn't fire there. Fix and test in `phone-controls`.

## Reviewer verdict
Round 1: FAIL. No evidence for companion AC24 (screen stays on), or for
calorie-fix AC16/AC17 (display-only and non-cycling unchanged); PR text
inaccuracies. Fixed: AC24 recorded on device, the owner accepted AC16/AC17 on
code inspection, text corrected. Its "missing history" note came from a
shallow clone; with full history every cited commit is an ancestor.

Round 2: **PASS WITH NOTES** (independent reviewer, HEAD `bdd44a0`). Notes:
- Sub-clauses with no test or recorded run, matching by code inspection, for
  the owner to accept at merge: AC24 (cleared in background), AC22 ("Couldn't
  reach the watch" error), AC18 (immediate send on pause and resume), AC17
  (display-only not mirrored), AC20 (start request ignored while active),
  AC27 (lag timing; phone backgrounded or locked).
- Mirroring-disconnect handler: see Known issue above.
- Fork identity (team, `com.anishp55.*`, App Group), `AGENTS.md` and the
  `CLAUDE.md` workflow section belong to neither spec; disclosed above.
- `VirtualBike.swift` is wholly DEBUG now, but the calorie-fix Design still
  calls its configs "pure", and `ARCHITECTURE.md` lists `ScriptedRideConfig`
  as unit-tested when it has no test.
- Stale "5 s gap" comments (disclosed in Deviations).
- Test weakening: none. Each test-lock line was committed by the owner; no
  locked file changed after its lock.
- Evidence holds for HEAD: same fingerprint `36c21949…`, clean tree.

## Dogfood
- [ ] Ran it on a real device/build and used the feature.
