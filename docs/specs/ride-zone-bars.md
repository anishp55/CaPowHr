# Ride zone bars

**Status:** approved (owner, 2026-12-21, from the mockups shown in chat)
**Spec file:** `docs/specs/ride-zone-bars.md`  ·  **Tests:** `CaPowHr Watch AppTests/RideZoneDisplayTests.swift`; the screens by the locked `CaPowHr iOS UITests/CompanionUITests.swift`

## Problem / goal
The phone's ride screen shows 10-minute line graphs for power and heart rate. The owner wants a zone bar like Apple Fitness's instead: the current zone as a tall labelled block next to the other zones, with time in the current zone. Same for cycling power. The screen also gets a landscape layout.

## Acceptance criteria
**Pure** (`Shared/`)

1. AC1: `ZoneTimer` gives the total ride seconds (pauses excluded, because it is fed the ride's elapsed time) spent in the current zone over the whole ride: leaving a zone keeps its total and coming back continues it (owner, 2026-12-21, round 5). Time with no zone isn't counted. No zone gives nil; reset clears every total. A scripted 15-minute ride (zone changes both ways, a 60 s pause, a 20 s gap with no power zone) checks every second that each zone's shown time equals an independent count and never goes back (owner, 2026-12-21).
2. AC2: `ZoneBarModel.power` has 7 blocks in `ZonePalette.power`, `heartRate` 5 in `ZonePalette.heartRate`. The current block is the zone's index − 1, clamped to the bar; no zone means no current block.
3. AC3: `CompanionFormatter.zoneTime` reads like the ride timer ("4:12", "1:02:05"), "--" with none. `percentOfFTP` gives "87%" (rounded) and nil without watts or a positive FTP; `ftp` gives "FTP 210 W" or nil.

**Watch → phone**

4. AC6: `LiveRideSnapshot` gains optional `averageHeartRateBpm`, `hrZoneSeconds`, `powerZoneSeconds`, sent by the watch every second. `v` stays 1; a message without them still decodes; with them it round-trips. The watch keeps one `ZoneTimer` per kind, updated on each HealthKit zone change with the ride's elapsed time, reset at ride start.

**Phone screen** (`CaPowHr/PhoneViews.swift`)

5. AC4 (portrait, mockup 1): power block on bike rides (big watts; 7-block bar, current block tall with a bolt and "ZONE n", others dimmed; time in zone left; "FTP n W" and "% of FTP" right, left out without an FTP), then the heart-rate block (big bpm; 5-block bar with a heart and "ZONE n"; time in zone left; ride average HR right), then the existing grid. Rows, runs and walks keep speed as the big number with no bar. The line graphs are removed.
6. AC5 (landscape, mockup 3): three columns: power (or speed), heart rate, and a box listing Time, cadence, speed (or power), distance and kcal. The iOS app allows landscape.
8. AC8: (round 5) Snapshots that arrive more than 3 s after they were sent are backlog from the background and are skipped; from each delivery only the newest current snapshot is applied, so the screen jumps to now instead of replaying.
7. AC7: The locked iOS UI test passes unchanged: the bars carry the graphs' identifiers (`hero.graph`, `hr.graph`), and `hero.zone`/`hr.zone` and the value labels keep their text ("Z4", "182 W", "148 bpm").

## Out of scope
- The watch's own screens.
- Storing zone history (`RideHistory` stays, unused by the screen).

## Design
- **Affected files:** `Shared/ZoneTimer.swift`, `Shared/ZoneBarModel.swift` (new); `Shared/LiveRideSnapshot.swift`, `Shared/CompanionFormatter.swift`; watch `WorkoutManager.swift` (timers), `CompanionSender.swift` (snapshot fields), `WorkoutStatsTracker.swift` (live average); phone `PhoneViews.swift`, `CompanionSession.swift` (FTP), `ZoneContextPublisher.swift` (reports the FTP it sends), `CaPowHrPhoneApp.swift`; `CaPowHr.xcodeproj` (iOS landscape orientations).
- **FTP on the phone:** the FTP in the last `PowerZoneContext` the phone sent.
- **Risk paths touched:** `CaPowHr.xcodeproj/` (orientation build setting), `WorkoutManager.swift` (no persistence change).

## Plan
- [ ] 1. Failing tests for AC1–AC3, AC6 with stubs; red run on Codex; owner locks them
- [x] 2. Pure types and formatter
- [x] 3. Watch: timers, average HR, snapshot fields
- [x] 4. Phone: portrait and landscape screens, FTP, orientation setting
- [ ] 5. Device check (portrait and landscape, a ride with zone changes)
- [x] 6. ARCHITECTURE.md (snapshot fields)

## Deviations
- Red tests and stubs pushed red, implementation before the lock (same overnight pattern as mirroring-recovery and effort-score).
- No zone time shows "--" (the app's existing missing-value text), not "–".
- Branched from `feature/effort-score`.
- Round 2 (owner, 2026-12-21, from the round-1 screenshots): the current block took the whole bar, so block widths are now set explicitly (current 2.6× the others); the landscape metrics box is wider with larger text. The demo feed now sends zone times, average HR and an FTP of 200 so simulator screenshots show them.
- Round 3 (owner, 2026-12-21): blocks step up like stairs, zone 1 at 35% of the bar's height rising evenly to 100% for the top zone; the current block keeps its step height, wider and in full colour.
- Round 5 (owner, 2026-12-21, after a ride): round-4 sizing kept (stairs made the current zone small in low zones); time in zone is the ride total per zone (AC1 changed, tests not yet locked); backlog skipping (AC8).
- Round 4 (owner, 2026-12-21: "replicate Apple Fitness's sizing"): replaces round 3's stairs. Measured from the owner's Apple Watch screenshot: current zone full height and 2.5× as wide as the others; the others equal, 23% of its height. Apple's view doesn't step.
