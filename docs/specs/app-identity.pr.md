## Summary
The signing team, bundle-ID prefix and App Group now come from one config
file instead of 32 typed-in values. Nothing changes for the app on the
owner's devices: same team, IDs and App Group.

- (AC1, AC2) The watch app reads its App Group from the `CaPowHrAppGroup`
  Info.plist key through the new pure `AppIdentity`; a missing, empty,
  non-text or unexpanded value gives `nil` (the complication mirror is then
  skipped; no setting is lost).
- (AC3, AC4) The built watch app carries a resolved App Group that
  `AppSettings` uses, and its bundle ID and App Group share one prefix.
- (AC5) On `dev` every target builds as today: team `5PR69DX6MH`,
  `com.anishp55.*`, `group.com.anishp55.CaPowHr` (via the fork-only
  `Config/Identity.fork.xcconfig`).
- (AC6) Without the fork file (what `main` will have), the same project builds
  upstream's identity.
- (AC7) A gitignored `Config/Identity.local.xcconfig` overrides both.
- (AC8) No identity value is left in Swift, plists, entitlements, the project
  or scripts.
- (AC9) `scripts/sim-companion.sh` reads both bundle IDs from the built apps.
- (AC10) Installed in place on iPhone 14 Pro and S12: signing unchanged, the
  signed watch app and complication carry the App Group (install log). The
  owner then checked on the devices: settings unchanged, Strava still
  connected, no new Health prompt (his confirmation, recorded in the spec's
  Deviations; not in the log).

Spec: `docs/specs/app-identity.md`

## Deviations from spec
- Red tests and stub were pushed red (cross-machine rule).
- AC10 part 3 (the complication follows the last workout type) needs a
  connected machine to start a workout; it moves to Dogfood below. The signed
  App Group entitlement on both device binaries is in the install log.
- The verify block below is Codex's `VERIFY_UI=1` run on `a38ddc3` plus the
  then-uncommitted `project.pbxproj`, which it committed unchanged as
  `4b43ddf`. Its fingerprint `d2757111…` equals this PR's HEAD: every later
  commit is docs only. A unit-only re-run on `f557f51` (same fingerprint)
  also passed (`docs/diag/app-identity-device-install.log`).
- The green log has no per-test lines; AC1–AC4 passing is from the count
  (90 = 86 existing + 4 new, 0 failed).
- AC6/AC7 are checked through build settings only: simulator builds aren't
  signed under the other teams.

## Verification evidence
```
=== VERIFY SUMMARY ===
finished: 2026-12-11 00:25:03 EST
commit: a38ddc3 (feature/app-identity) + uncommitted changes
fingerprint: d27571110942281d466afb318addccc132ff5509
build+typecheck: PASS (12s)
ios build: PASS (7s)
lint: SKIP (no linter configured)
unit tests: PASS (55s) — 90 passed, 0 failed
ui tests: PASS (74s) — 3 passed, 0 failed
ios ui tests: PASS (151s) — 2 passed, 0 failed
RESULT: PASS
```
Logs: `docs/diag/app-identity-red.log`, `app-identity-green.log` (AC5–AC9
outputs), `app-identity-device-install.log`.

## Tests
- Added: `CaPowHr Watch AppTests/AppIdentityTests.swift` (AC1–AC4, 4 tests;
  locked in `800c209`)
- Changed assertions: none

## ⚠️ Human eyeball
- `Config/Identity.xcconfig`: new; upstream's team/prefix as defaults, includes the fork and local files.
- `Config/Identity.fork.xcconfig`: new, fork-only; owner's team and `com.anishp55`.
- `CaPowHr Watch App/CaPowHr.entitlements`, `CaPowHrComplications/CaPowHrComplications.entitlements`: App Group is `$(CAPOWHR_APP_GROUP)`.
- `CaPowHr Watch App/Info.plist`, `CaPowHrComplications/Info.plist`: new `CaPowHrAppGroup` key.
- `CaPowHr.xcodeproj/project.pbxproj`: project base configuration = `Identity.xcconfig`; target-level team removed; bundle IDs and companion ID use `$(CAPOWHR_BUNDLE_PREFIX)`.
- `CaPowHr Watch App/AppSettings.swift`: `appGroupIdentifier` is now `String?` from Info.plist.
- `CaPowHrComplications/CaPowHrComplicationsBundle.swift`: App Group from its own Info.plist.
- `scripts/sim-companion.sh`: bundle IDs read from the built apps.
- `.claude/test-lock`: adds `AppIdentityTests.swift` (owner's lock commit).

## Reviewer verdict
**PASS WITH NOTES** (round 2, HEAD 8ffb601; round 1 FAILed on the PR claiming
the install log showed settings/Strava/Health kept: reworded to the owner's
on-device confirmation).

Notes:
- The verify block is for `a38ddc3` + the pbxproj later committed as
  `4b43ddf`; the reviewer recomputed the fingerprint at HEAD
  (`d2757111…`, match) and found every later commit docs only.
- AC1–AC4 passing is inferred from the count (90 = 86 + 4); AC6/AC7 rest on
  build settings only. Both disclosed above.
- AC10's kept-state checks rest on the owner's confirmation, not a log.
- No scope creep; pbxproj diff limited to the planned settings; test file
  unchanged since the lock; no assertion weakened.

## Dogfood
- [ ] On the next real ride, ride a different workout type than last time and check the complication button follows it (AC10 part 3).
