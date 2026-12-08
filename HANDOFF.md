# HANDOFF — chore/fork-setup (for Codex)

**Goal:** make this fork build, sign and install on the owner's own Apple
Watch under the owner's Apple developer team. Nothing else.

Read `AGENTS.md` and `CLAUDE.md` first. This branch also adds `AGENTS.md`.

## Why
The project is still configured for upstream's developer account:
`DEVELOPMENT_TEAM = UX8Q7W992R`, bundle IDs under `com.MulcahyHeavyIndustries`,
and App Group `group.com.MulcahyHeavyIndustries.CaPowHr`. The owner's team
can't sign those, so nothing installs until they change.

New identifiers also let this build sit alongside the App Store CaPowHr on the
watch, which stays as a fallback.

## Before you start: ask the owner for
1. **Team:** their Apple developer team (Xcode → Settings → Accounts).
   Note whether it is a paid account or a free personal team.
2. **Bundle ID prefix** to replace `com.MulcahyHeavyIndustries`
   (reverse-DNS they control, e.g. `com.example`). Call it `<PREFIX>` below.

## Steps
1. `scripts/setup.sh`, then `git pull`.
2. **In Xcode** (not by hand-editing `project.pbxproj`), for every target
   (`CaPowHr`, `CaPowHr Watch App`, `CaPowHrComplicationsExtension`,
   `CaPowHr Watch AppTests`, `CaPowHr Watch AppUITests`):
   - Signing & Capabilities → Team = the owner's team, Automatic signing.
   - Bundle Identifier: replace `com.MulcahyHeavyIndustries` with `<PREFIX>`,
     keeping the rest of each ID exactly as it is:

     | Target | New bundle ID |
     |---|---|
     | CaPowHr (iOS container) | `<PREFIX>.CaPowHr` |
     | CaPowHr Watch App | `<PREFIX>.CaPowHr.watchkitapp` |
     | Complications | `<PREFIX>.CaPowHr.watchkitapp.complications` |
     | Unit tests | `<PREFIX>.CaPowHr-Watch-AppTests` |
     | UI tests | `<PREFIX>.CaPowHr-Watch-AppUITests` |

3. **App Group:** in Signing & Capabilities for the watch app and the
   complications extension, replace `group.com.MulcahyHeavyIndustries.CaPowHr`
   with `group.<PREFIX>.CaPowHr` (this updates both `.entitlements` files).
   Then change the same string in exactly these two Swift files:
   - `CaPowHr Watch App/AppSettings.swift` (`appGroupIdentifier`)
   - `CaPowHrComplications/CaPowHrComplicationsBundle.swift` (`UserDefaults(suiteName:)`)
   `grep -rn MulcahyHeavyIndustries --include=*.swift --include=*.entitlements .`
   must return nothing afterwards.
4. Keep HealthKit, Background Modes and everything else unchanged.
5. `scripts/verify.sh` must pass.
6. Build and install **CaPowHr Watch App** on the owner's real watch from Xcode.
   Open it once and accept the Health permissions.
7. Commit (one commit, message `Fork setup: owner signing, bundle IDs, App Group`),
   push to `chore/fork-setup`.

## Out of scope
- Any behaviour change, refactor or warning cleanup.
- Strava credentials (leave `Config/Secrets.xcconfig` blank; Strava stays off).
- Other branches.

## Report back
Per `AGENTS.md`, plus:
- paid or free team (a free team's builds expire after 7 days)
- whether any capability (HealthKit, App Groups) failed to provision
- whether the app installed and launched on the watch

The owner deletes this `HANDOFF.md` before merging.
