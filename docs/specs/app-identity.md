# App identity from one config file

**Status:** shipped <!-- draft | approved | in progress | shipped --> (approved by the owner 2026-12-11 with the test lock; PR into `dev`)
**Spec file:** `docs/specs/app-identity.md`  ·  **Tests:** `CaPowHr Watch AppTests/AppIdentityTests.swift`
**Branch:** `feature/app-identity` (from `dev`) → PR into `dev`. Upstream slice 2 is cut from `main` later (`docs/FORK.md`).

## Problem / goal
The signing team, bundle-ID prefix and App Group are typed into 32 places:
26 build settings in `project.pbxproj` (team and bundle ID in 12 target
configurations, plus the companion ID), two entitlements files, two Swift
files and `scripts/sim-companion.sh`. The fork differs from upstream
only in these values, so every app change that touches the project carries the
owner's identity with it, and every merge from `main` risks bringing
upstream's back. After this change the identity comes from
`Config/Identity.xcconfig`: upstream's values by default, the owner's from one
fork-only file on `dev`, and anyone's from a gitignored local file. Nothing
changes for the app on the owner's watch: same team, IDs and App Group.

## Acceptance criteria
**Reading the App Group** (`AppIdentity`, unit tests)
1. AC1: `AppIdentity.appGroup(in:)` returns the string stored under the
   Info.plist key `CaPowHrAppGroup` (`AppIdentity.appGroupInfoKey`).
2. AC2: It returns `nil` when the dictionary is `nil`, the key is missing, or
   the value is empty, not a string, or an unexpanded build setting
   (contains `$(`).

**The built watch app** (unit tests; they run inside the watch app)
3. AC3: The watch app's Info.plist has a resolved `CaPowHrAppGroup` starting
   with `group.`, and `AppSettings.appGroupIdentifier` equals it.
4. AC4: The watch app's bundle ID is `<prefix>.CaPowHr.watchkitapp` and its
   App Group is `group.<prefix>.CaPowHr`, with the same non-empty `<prefix>`.

**Build settings** (Codex, from `xcodebuild -showBuildSettings` and the
processed entitlements; logged in `docs/diag/app-identity-green.log`)
5. AC5: On `dev`, with no local file, every target resolves to today's
   identity: team `5PR69DX6MH`; bundle IDs `com.anishp55.CaPowHr`,
   `.CaPowHr.watchkitapp`, `.CaPowHr.watchkitapp.complications`,
   `com.anishp55.CaPowHr-Watch-AppTests`, `-Watch-AppUITests`,
   `-iOS-UITests`; watch `WKCompanionAppBundleIdentifier`
   `com.anishp55.CaPowHr`; App Group `group.com.anishp55.CaPowHr` in the
   processed entitlements of the watch app and the complication.
6. AC6: With `Config/Identity.fork.xcconfig` moved aside (what `main` will
   have), the same check gives upstream's identity: team `UX8Q7W992R`,
   `com.MulcahyHeavyIndustries.*` and `group.com.MulcahyHeavyIndustries.CaPowHr`.
7. AC7: A `Config/Identity.local.xcconfig` with `DEVELOPMENT_TEAM = ABCDE12345`
   and `CAPOWHR_BUNDLE_PREFIX = com.example` overrides both: team
   `ABCDE12345`, `com.example.*` IDs, `group.com.example.CaPowHr`. `git status`
   doesn't list the file (gitignored).
8. AC8: No identity value appears outside `Config/Identity*.xcconfig`:
   `git grep -nE 'anishp55|MulcahyHeavyIndustries|5PR69DX6MH|UX8Q7W992R' -- '*.swift' '*.plist' '*.entitlements' '*.pbxproj' '*.xcscheme' '*.xcconfig' 'scripts/' ':!Config/Identity.xcconfig' ':!Config/Identity.fork.xcconfig'`
   prints nothing.
9. AC9: `scripts/sim-companion.sh demo` still runs, taking both bundle IDs
   from the built apps.

**Device** (manual, owner's Series 12 + iPhone 14 Pro)
10. AC10 (manual): Installed over the current build, the watch and iPhone apps
    install and launch with no signing or provisioning error. Settings,
    Health permissions and the Strava sign-in are kept (no new prompts). After
    a ride of another type, the complication shows that type (the App Group
    entitlement provisions through the build setting).

## Out of scope
- Strava client ID/secret, the `capowhr://` callback and the Keychain service
  name (not tied to the team or bundle IDs).
- Version and build numbers, display names, the Xcode Cloud workflow.
- Cutting upstream slice 2 from `main` (later, per `STATE.md`).

## Design
- **Three config files, later ones win:**
  - `Config/Identity.xcconfig` (tracked, **identical on `main` and `dev`**):
    `DEVELOPMENT_TEAM = UX8Q7W992R`, `CAPOWHR_BUNDLE_PREFIX = com.MulcahyHeavyIndustries`,
    `CAPOWHR_APP_GROUP = group.$(CAPOWHR_BUNDLE_PREFIX).CaPowHr`, then
    `#include? "Identity.fork.xcconfig"` and `#include? "Identity.local.xcconfig"`.
    The header says to set the team here, not in Xcode's Signing tab (the tab
    writes a target-level team that silently wins over this file).
  - `Config/Identity.fork.xcconfig` (tracked on `dev` only, fork-only path):
    `DEVELOPMENT_TEAM = 5PR69DX6MH`, `CAPOWHR_BUNDLE_PREFIX = com.anishp55`.
  - `Config/Identity.local.xcconfig`: one developer's machine; already
    gitignored by `*.local.xcconfig`.
  - The App Group is always derived from the prefix (no separate knob); AC4
    holds the two together.
- **Project** (Codex, in Xcode; not by hand-editing `project.pbxproj`):
  - Project-level Debug and Release are based on `Config/Identity.xcconfig`
    (the watch and iPhone targets keep `Secrets.xcconfig` as their own base).
  - `DEVELOPMENT_TEAM` is deleted from every target, so the project value
    applies.
  - `PRODUCT_BUNDLE_IDENTIFIER` = `$(CAPOWHR_BUNDLE_PREFIX)` + today's suffix
    for all six targets; watch `INFOPLIST_KEY_WKCompanionAppBundleIdentifier`
    = `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr`.
  - Nothing else in the project changes.
- **Entitlements:** the watch app and the complication list
  `$(CAPOWHR_APP_GROUP)`. Xcode expands build settings in entitlements.
- **Info.plist:** `CaPowHr Watch App/Info.plist` and
  `CaPowHrComplications/Info.plist` gain `CaPowHrAppGroup` =
  `$(CAPOWHR_APP_GROUP)`.
- **Swift:**
  - New pure `CaPowHr Watch App/AppIdentity.swift`: `appGroupInfoKey`,
    `appGroup(in:)` (AC1, AC2).
  - `AppSettings.appGroupIdentifier` becomes
    `AppIdentity.appGroup(in: Bundle.main.infoDictionary)` (`String?`);
    `sharedDefaults` is `nil` when it is. `lastWorkoutType` already writes
    the App Group through `sharedDefaults?`, so a broken build loses only
    the complication's mirror, never a setting.
  - The complication reads `CaPowHrAppGroup` from its own Info.plist (it
    doesn't compile watch-app files; two lines, comment points to
    `AppIdentity`). Missing → today's fallback, "Start Ride".
- **Scripts:** `scripts/sim-companion.sh` reads `CFBundleIdentifier` from the
  built `CaPowHr.app` and `CaPowHr Watch App.app` after its build step.
- **Data / model changes:** none. On `dev` the identity values are unchanged,
  so the App Group container, `UserDefaults`, Keychain items (default access
  group = team + bundle ID) and Health permissions on the owner's devices
  stay as they are.
- **Edge cases:**
  - Xcode's Signing tab or App Groups capability editor can write literal
    values back over the variables; AC8's grep catches it.
  - `main` has five targets (no iOS UI tests, no companion keys); slice 2 on
    `main` covers only those.
  - Simulator builds don't need the team to be in Xcode's accounts, so AC6/AC7
    are checked through build settings, not by signing.
- **Risk paths touched (from CLAUDE.md):** `Config/*.xcconfig`,
  `**/*.entitlements`, `**/Info.plist`, `CaPowHr.xcodeproj/` (build
  settings), `AppSettings.swift` (App Group), `CaPowHrComplications/`,
  `scripts/`.
- **Rejected:** different values in `Config/Identity.xcconfig` on each branch
  (the file differs forever and the first `main` → `dev` merge after slice 2
  conflicts; the decision log wants fork-only material in separate files).
  Hard-coding the App Group with `#if` (still an identity in Swift).

## Plan
- [x] 1. Failing tests for AC1–AC4 in `CaPowHr Watch AppTests/AppIdentityTests.swift` and an `AppIdentity` stub; Codex red run (`docs/diag/app-identity-red.log`); Claude validates; owner locks
- [x] 2. Claude: `AppIdentity`, `AppSettings`, complication read, both Info.plists, both entitlements, `Config/Identity.xcconfig`, `Config/Identity.fork.xcconfig`, `scripts/sim-companion.sh` (pushed unbuilt: the build only resolves once task 3 wires the project)
- [x] 3. Codex: project wiring in Xcode; `VERIFY_UI=1 scripts/verify.sh` green; AC5–AC9 checks (`docs/diag/app-identity-green.log`)
- [x] 4. Device install over the current build (AC10; part 3 moved to Dogfood)
- [x] 5. Docs: `docs/ARCHITECTURE.md` (identity), `docs/FORK.md` (identity now one file), `docs/decisions.md`, `CLAUDE.md` lesson (Signing tab), Deviations; then `/ship`

## Deviations
<!-- Filled in during /build: what departed from this spec, where, and why. "none" if none. -->
- Task 1 tests and stub are pushed red (cross-machine rule, `CLAUDE.fork.md`). Red run `docs/diag/app-identity-red.log` (`236c606`): builds pass, 86 existing tests pass, AC1/AC3/AC4 fail and AC2 passes as predicted; locked `800c209`.
- Task 2 is pushed unbuilt: until task 3 bases the project on `Config/Identity.xcconfig`, `$(CAPOWHR_APP_GROUP)` in the plists and entitlements is empty.
- Task 3 green run `docs/diag/app-identity-green.log` (`4b43ddf`, tested tree = committed tree, fingerprint `d2757111`): 90 unit, 3 watch UI, 2 iOS UI tests pass; AC5–AC9 pass. Simulator builds put entitlements in `*-Simulated.xcent` (the plain `.xcent` is empty), which is where AC5's App Group shows.
- AC10 install (`docs/diag/app-identity-device-install.log`, `f557f51`): both apps installed in place on iPhone 14 Pro and S12 (iOS/watchOS 27.2.1), no signing changes, clean tree. The signed watch app and complication both carry `group.com.anishp55.CaPowHr`, which proves the App Group provisions through the variable. The complication check (AC10 part 3) needs a connected machine to start a workout; it moves to the next real ride (PR Dogfood).
- AC10's kept-state checks confirmed by the owner on the devices after the install (2026-12-11, in the Claude session): watch settings unchanged, Strava still connected, no new Health prompt on the watch or the iPhone. Not in the install log, which only Codex writes.
- Docs (task 5) done before the device install (task 4) so Codex can log AC10 without a concurrent commit.
