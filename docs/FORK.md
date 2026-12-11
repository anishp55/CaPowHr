# Fork layer (`dev` only)

What on `dev` must never reach `main` or upstream (lmmulcahy/CaPowHr), and
which paths make up each upstream slice. Branch model: `docs/decisions.md`,
2026-12-10. Rules: `CLAUDE.fork.md`. Baseline: `main` = upstream `8c79e93`.

Keep this file current: add a path here the moment it becomes fork-only, and
move a slice's paths when the slice merges.

## 1. Fork-only paths (never on `main`)

| Path | What it is |
|---|---|
| `CLAUDE.fork.md` | Fork rules: branches, simulator pair, cross-machine workflow (imported by `CLAUDE.md`) |
| `docs/FORK.md` | This file |
| `AGENTS.md` | Codex rules |
| `HANDOFF.md` | Codex task file; exists only while a handoff is open |
| `docs/diag/` | Codex result logs and screenshots |
| `scripts/sim-pair.env` | The owner's primary simulator pair (UDIDs) |
| `STATE.md` (dev's content) | Fork snapshot. The file exists on `main` too, with upstream's content: never carry dev's version over |
| `docs/specs/ios-companion-brief.md` | Owner's kickoff brief (team, bundle prefix) |
| `docs/specs/ios-companion.pr.md` | Draft text of closed PR #1 |
| `docs/specs/phone-controls-draft.md` | Draft ACs for fork work not yet planned as a slice |
| `Config/Identity.fork.xcconfig` | The owner's team and bundle prefix; overrides `Config/Identity.xcconfig` |

### Fork-only lines inside shared files
| File | Fork-only content |
|---|---|
| `CLAUDE.md` | The `@CLAUDE.fork.md` import line |
| `docs/decisions.md` | 2026-12-10 "Fork branch model" entry |
| `docs/specs/app-identity.md` | The `dev` values and `Identity.fork.xcconfig` mentions; trim for slice 2 |
| Specs (`calorie-fix.md`, `ios-companion.md`) | Deviations and plan notes that cite Codex, `HANDOFF.md`, `docs/diag/` or the simulator pair. Trim them when the spec goes upstream with its slice |

## 2. Upstream slices → paths

**PRs into `main` (the fork's and upstream's) carry only the code, tests and
docs the slice needs** (owner, 2026-12-11). No `docs/diag/` logs or screenshots, no `HANDOFF.md`, no
`*.pr.md` drafts, and no links to any of them in the PR text: the evidence
stays on `dev`, and the PR body states results in words. Specs that go along
are trimmed of Codex, `docs/diag/` and simulator-pair references.

Order and dependencies: `STATE.md` Next Steps. "Hunks" = only the parts of a
shared file that belong to that slice; the rest of the file stays out.

### 1. `app-identity` (no dependencies; first, so later slices build as the owner's app via `Identity.local.xcconfig`)
- New: `Config/Identity.xcconfig` (identical on both branches), `CaPowHr Watch App/AppIdentity.swift`, `CaPowHr Watch AppTests/AppIdentityTests.swift`, `docs/specs/app-identity.md` (trimmed)
- Changes: `project.pbxproj` (project base configuration, no target-level team, `$(CAPOWHR_BUNDLE_PREFIX)` bundle IDs), both `.entitlements`, `CaPowHr Watch App/Info.plist`, `CaPowHrComplications/Info.plist`, `CaPowHrComplications/CaPowHrComplicationsBundle.swift`, `AppSettings.swift` (`appGroupIdentifier`), `.claude/test-lock` (`AppIdentityTests.swift`), `docs/ARCHITECTURE.md` (identity), `docs/decisions.md` (2026-12-11 entry), `CLAUDE.md` (Signing-tab lesson)
- Not: `Config/Identity.fork.xcconfig`; `scripts/sim-companion.sh` goes with slice 5
- `main` has five targets (no iOS UI tests, no `WKCompanionAppBundleIdentifier`), so the pbxproj part is redone there for those only

### 2. `calorie-fix` (no dependencies)
- New: `CaPowHr Watch App/PowerEnergyAccumulator.swift`, `CaPowHr Watch App/VirtualBike.swift` (DEBUG only), `CaPowHr Watch AppTests/CalorieFixTests.swift`, `docs/specs/calorie-fix.md`
- Whole-file changes: `CaPowHr Watch App/EnergyOwnership.swift`, `CaPowHr Watch App/SettingsView.swift`
- Hunks: `AppSettings.swift` (`CalorieSource.power`, `resolve`), `HealthKitManager.swift` (Active/Basal Energy read access; `addEnergyBurnedSample` completion), `WorkoutManager.swift` (power-energy ownership and booking; DEBUG virtual bike and scripted ride, minus the "phone-start" branch), `CaPowHrApp.swift` (DEBUG `runScriptedRideIfConfigured`), `.claude/test-lock` (`CalorieFixTests.swift`), `docs/decisions.md` (2026-12-08 entry), `docs/ARCHITECTURE.md` (calorie parts), `CLAUDE.md` (calorie lesson)
- Also needed: the watch `NSHealthShareUsageDescription` in `project.pbxproj` should mention energy. On `dev` it changed with ios-companion (`f16bf2d`), together with cycling power
- Source: `git diff 8c79e93 87c332b` minus the fork setup (`2256d68`, `3b2de70`, `6c491a6`), `HANDOFF.md`, `STATE.md` and `docs/diag/`; plus `4364769` (VirtualBike DEBUG-only)

### 3. `verify-tooling` (no dependencies)
- `scripts/verify.sh`: exact counts from the `.xcresult`, iOS build and iOS UI-test steps; `source sim-pair.env` only if the file exists; iOS UI-test step skips when its target is absent
- `CLAUDE.md`: the "Pick simulators by UDID…" line (`VERIFY_IOS_DEST`, never erase a simulator)
- Not `scripts/sim-pair.env` (fork-only)

### 4. `watch-zones` (needs 2; sent with 5)
- New: `Shared/PowerZonePlan.swift`, `Shared/PowerZoneContext.swift`, `Shared/BestTwentyMinutePower.swift`
- Hunks: `HealthKitManager.swift` (Cycling Power read; `setCustomZoneConfiguration` before collection; `didUpdateWorkoutZone` and `ZoneReading`), `WorkoutManager.swift` (zone status at start, current HR/power zone), `AppSettings.swift` (`powerZoneContext` storage), watch `NSHealthShareUsageDescription` (cycling power), `docs/ARCHITECTURE.md` and `docs/decisions.md` (zone parts of the 2026-12-10 companion entry)
- Goes upstream **together with slice 5** (owner, 2026-12-10). The behaviour is already proven on `dev`; the reason is that the watch gets its FTP only from the iPhone (ios-companion AC13), so without slice 5 the zones would almost always read "FTP pending". One PR also keeps `IOSCompanionTests.swift` whole.

### 5. `ios-companion` (needs 1, 3; one PR with 4)
- iPhone app: `CaPowHr/` (all files, incl. `Info.plist`, `CaPowHr.entitlements`), `CaPowHr iOS UITests/`, `CaPowHr.xcodeproj/xcshareddata/xcschemes/CaPowHr.xcscheme`
- Shared: `LiveRideSnapshot.swift`, `CompanionRideState.swift`, `CompanionFormatter.swift`, `RideHistory.swift`, `ZonePalette.swift`, `SimulatorCompanionTransport.swift`
- Watch, new: `AppDelegate.swift`, `CompanionSender.swift`, `WorkoutStartRequest.swift`, `ZoneContextReceiver.swift`
- Watch, hunks: `CaPowHrApp.swift` (app delegate), `HealthKitManager.swift` (mirroring: `startMirroring`, `sendToCompanion`, remote-device disconnect), `WorkoutManager.swift` (snapshots, AC33 stand-in, phone-start branch of the scripted ride)
- Project: iOS target settings, iOS UI test target, `WKCompanionAppBundleIdentifier`, `WKRunsIndependentlyOfCompanionApp`, `WKWatchOnly = NO` in `project.pbxproj`
- Tests: `IOSCompanionTests.swift`, `IOSCompanionChartTests.swift`; `.claude/test-lock` lines for them and `CaPowHr iOS UITests/*.swift`
- Tooling: `scripts/sim-companion.sh` (needs the simulator pair made optional and its output folder moved out of `docs/diag/` first)
- Docs: `docs/specs/ios-companion.md`, `docs/decisions.md` (2026-12-10 companion entry, reworded: upstream's 2026-09-03 watch-only decision is theirs to reverse), `docs/ARCHITECTURE.md` (companion parts), `CLAUDE.md` (WatchConnectivity, the iOS-target line, the mirroring lesson)
- Ask the maintainer before sending (reverses their 2026-09-03 decision)
