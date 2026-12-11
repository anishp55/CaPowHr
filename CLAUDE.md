# CaPowHr — Claude rulebook

Standalone Apple Watch app (watchOS 11.5+) that records indoor workouts from BLE
gym equipment (FTMS bikes/treadmills/rowers, power, CSC) into Apple Health.
Product: `docs/PRD.md`. How the loop works: `docs/WORKFLOW.md`.

## Commands
- **Verify (the gate):** `scripts/verify.sh` (build + typecheck + lint + unit tests, ~80s).
  `VERIFY_UI=1 scripts/verify.sh` adds UI tests. Evidence → `.claude/last-verify.log`.
- Build: `xcodebuild build-for-testing -project CaPowHr.xcodeproj -scheme "CaPowHr Watch App" -destination id=<watch sim udid>`
- Unit tests: `... test-without-building -only-testing:"CaPowHr Watch AppTests"`
- Typecheck = the build. Lint: none configured (SwiftLint not installed).
- Pick simulators by **UDID**, not name; two watchOS 27.0 runtimes make names ambiguous. **All testing uses the primary pair** in `scripts/sim-pair.env` (Apple Watch Series 12 46mm + iPhone 13); `verify.sh` and `sim-companion.sh` default to it. Override: `VERIFY_DEST=id=<udid>` / `VERIFY_IOS_DEST`, or `SIM_WATCH` / `SIM_PHONE`. Never erase a simulator.
- New clone/worktree: `scripts/setup.sh` (installs `.githooks/`).

## Architecture boundaries (details: `docs/ARCHITECTURE.md`)
- Use existing frameworks only (SwiftUI, HealthKit, CoreBluetooth, WidgetKit, AuthenticationServices, WatchConnectivity for the iPhone companion). **Ask before adding any dependency.**
- `WorkoutManager` is the single coordinator; views don't talk to `BluetoothManager`/`HealthKitManager` directly.
- BLE byte parsing stays in pure `*SensorParser` / `BLEDataReader` types with unit tests.
- Put new testable logic in pure types (like `EnergyOwnership`, `DistanceEstimator`), not in views or managers.
- Folder-synced Xcode groups: add files on disk; don't hand-edit `project.pbxproj`.
- The watch is the recorder and BLE hub. The `CaPowHr` iOS target is the companion (live ride display, start from phone, Health reads for zones; `docs/specs/ios-companion.md`); iOS-only code goes in `CaPowHr/`, code both use goes in `Shared/`.

## Change rules
- **Quick Path** (typo, one-line fix, copy change, obvious bug, no risk path): implement → `scripts/verify.sh` → commit.
- **Full Path** (any feature, behavior change, persistence change, or risk-path touch): `/spec <feature>` → human approves → `/build <feature>` → `/ship <feature>`.
- Feature branch + PR for non-trivial work; never merge your own PR. Stage only files you changed.
- Never use `--no-verify`. The hooks block it anyway.

## Risk paths: any diff here goes in the PR's ⚠️ Human eyeball section
- **Auth/credentials/keychain:** `Shared/KeychainStore.swift`, `Shared/StravaConfig.swift`, `CaPowHr Watch App/StravaAuthManager.swift`, `Config/*.xcconfig`, `**/*.entitlements`
- **Persistence formats** (UserDefaults keys/raw values, App Group, Codable): `CaPowHr Watch App/AppSettings.swift`, `TrustedDeviceStore.swift`, `WorkoutMetricsLayout.swift`, `WorkoutManager.swift` (`HeartRateSource` raw values), `CaPowHrComplications/`
- **Health data written / file formats:** `CaPowHr Watch App/HealthKitManager.swift`, `FITExporter.swift`, `BluetoothLogManager.swift`
- **Deletes user data:** `HealthKitManager.discardWorkout`, `WorkoutManager.discardCurrentWorkout`, `StravaAuthManager.logout`, `TrustedDeviceStore.forget`, `KeychainStore.delete`
- **Network/device contracts:** `StravaClient.swift`, `StravaUploader.swift`, `StravaAuthManager.swift`; BLE: `BluetoothManager.swift` (incl. FTMS Control Point writes), `*SensorParser.swift`, `BLEDataReader.swift`, `CSCDistanceEstimator.swift`
- **App config/privacy:** `**/Info.plist`, `**/PrivacyInfo.xcprivacy`, `CaPowHr.xcodeproj/` (build settings, schemes)
- **Payments/IAP:** none in this app.
- **Workflow guardrails:** `scripts/`, `.githooks/`, `.claude/` (hooks, agents, skills, test-lock)

## Testing rules
- Write tests from acceptance criteria **before** implementation; show them failing; human locks them.
- New feature tests go in `CaPowHr Watch AppTests/<Feature>Tests.swift` (Swift Testing). Name tests after ACs.
- **Never weaken, delete, or skip an existing assertion** to make a test pass. If a test seems wrong, stop and say so.
- Files in `.claude/test-lock` are uneditable (hook-enforced). Only the human runs `scripts/lock-tests.sh` / `scripts/unlock-tests.sh`.

## Cross-machine workflow (this fork)
- **Claude runs only as a cloud session in the owner's browser.** It has no
  Xcode, simulator or device, so it cannot build, run tests or check its own
  code. The owner can't run Claude Code locally (no desktop app, no CLI).
- **Codex on the owner's Mac is the only builder.** It runs `scripts/verify.sh`,
  simulator runs and device installs, following the branch's `HANDOFF.md`
  (rules in `AGENTS.md`). Results come back only through files Codex pushes.
- Every `HANDOFF.md` names the `docs/diag/` file Codex must push results to,
  and tells Codex to report every file it changed, with its diff, even when a
  commit was blocked (the pre-commit hook blocks commits while tests are red).
- Red-phase tests and stubs are pushed red (they can't stay uncommitted
  across machines). Note it in the spec's Deviations.
- **Test locking:** never ask the owner to lock tests until Claude has
  validated Codex's red-run log from `docs/diag/`: build passed, every
  pre-existing test passed, each new test failed or passed exactly as predicted
  from the stubs, and nothing changed locally that isn't committed. If anything
  is off, fix it first; don't hand the owner a problem to diagnose. When asking
  for the lock, give (1) a one-line plain-English rule per test mapped to its
  AC, (2) which tests pass on stubs and why that's expected, and (3) the exact
  commands. The owner approves the rules, not the Swift.
- Same standard for any other decision: validate the evidence first, then ask.

## Docs duty
When a task finishes: update `docs/specs/<feature>.md` (tick plan boxes, record Deviations).
Append to `docs/decisions.md` if a real decision was made. Update `docs/ARCHITECTURE.md` if structure changed.
Update `STATE.md` at session end (snapshot, not log).

## Lessons (max ~10, one line each; prune old ones)
- Reproduce a bug on the real failure (often a device BLE log) before fixing; first guesses here have been wrong.
- `HeartRateSource.bike` raw value `"bike"` is stored on users' watches; renaming the case label is fine, the raw value is not.
- The complication reads `lastWorkoutType` from the App Group, so write it through `AppSettings.lastWorkoutType` only.
- FTMS fields are optional per flags bit; a missing field must not shift later offsets. Test with real captured hex frames.
- Cycling calories: Power owns them by default (watts × s ÷ 1004); Apple's estimate needs Active/Basal Energy read access or it saves 0.
- Real-device behavior (BLE background, HealthKit save) can't be proven in the simulator; say so in the PR Dogfood notes.
- HealthKit workout mirroring never works between simulators; use the AC33 WatchConnectivity stand-in there and prove real mirroring on devices. To cut the watch–phone link on a device, turn off Bluetooth **and** Wi‑Fi in the Settings app (Control Center keeps the watch connected).
