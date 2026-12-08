# HANDOFF — feature/ios-companion: iOS target set-up + green run (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(plan task 2, then the verify run for tasks 3–5 and AC19).
Results go in **`docs/diag/ios-companion-green.log`**.

## Context
Claude has implemented the shared code, so all 33 `IOSCompanionTests` should
now pass. The iOS `CaPowHr` target has **no Sources or Frameworks build
phase**, so it compiles nothing today. Claude added a placeholder
`CaPowHr/CaPowHrPhoneApp.swift` (`@main`) and an **ios build** step to
`scripts/verify.sh`, which builds the `CaPowHr` scheme on an iPhone simulator
(override with `VERIFY_IOS_DEST=id=<udid>`).

## Steps
1. `git pull` on `feature/ios-companion`.
2. **In Xcode** (never hand-edit `project.pbxproj`), on the iOS target
   **CaPowHr**:
   a. Build Phases: add **Compile Sources** and **Link Binary With Libraries**
      if they're missing, so the synced folders `CaPowHr/` and `Shared/`
      compile. Keep **Embed Watch Content** as it is.
   b. Signing & Capabilities: add **HealthKit**. Leave Clinical Health
      Records and Background Delivery off. This creates
      `CaPowHr/CaPowHr.entitlements`.
   c. Build Settings (Info.plist values), for Debug and Release:
      - `NSHealthShareUsageDescription`: "CaPowHr reads your cycling workouts,
        power and FTP to set your power zones."
      - `NSHealthUpdateUsageDescription`: "CaPowHr starts and shows indoor
        workouts recorded by your Apple Watch."
   d. iOS Deployment Target: **18.0**. If Xcode doesn't allow 18.0, use the
      lowest it allows and say which.
   Change nothing else: no other targets, schemes or settings.
3. `scripts/verify.sh` on the usual watch simulator (don't erase it). Expect
   **PASS**.
4. If the build or a test fails, don't change any Swift file. You may fix
   only your own step 2 settings. Otherwise stop and report the first errors.
5. `cp .claude/last-verify.log docs/diag/ios-companion-green.log`, then append
   `=== git state ===` with `git status --porcelain` and `git log -1 --format=%H`.
6. Commit the project change, the new entitlements file and the log
   (`ios-companion: iOS target builds; green run`) and push. Never use
   `--no-verify`. If the pre-commit hook blocks the commit, push nothing and
   report.

## What Claude expects
- `build+typecheck: PASS`, `ios build: PASS`.
- Unit tests: **74 passed, 0 failed** (41 existing + 33 `IOSCompanionTests`).

## Report back
- Branch and final commit hash.
- The `=== VERIFY SUMMARY ===` block, or the first errors.
- Every file you changed, **with its diff** (`project.pbxproj` included),
  even if a commit was blocked.
- The deployment target you set, and anything that differed from the above.
