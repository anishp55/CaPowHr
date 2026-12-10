# HANDOFF — feature/ios-companion: iOS UI test target + exact test counts (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(AC31). Results go in **`docs/diag/ios-companion-ui-tests.log`**.

## Context
- `scripts/verify.sh` now counts tests from each step's `.xcresult` bundle
  (exact), instead of grepping the log, and `VERIFY_UI=1` adds an **ios ui
  tests** step.
- Claude wrote the iOS UI tests in the new folder `CaPowHr iOS UITests/`
  (`CompanionUITests.swift`). The target doesn't exist yet.
- If anything fails, **don't change any Swift or test file**. You may fix
  only your own Xcode target settings from step 2. Otherwise stop and report.

## Steps
1. `git pull` on `feature/ios-companion`.
2. **In Xcode** (never hand-edit `project.pbxproj`): add a **UI Testing
   Bundle** target named exactly **`CaPowHr iOS UITests`**, for iOS, with
   **CaPowHr** as the target application. Make its files come from the
   existing folder `CaPowHr iOS UITests/` (folder-synchronized group; delete
   any template file Xcode generates, keeping only `CompanionUITests.swift`).
   Same deployment target as the app (iOS 18.0). Add it to the **CaPowHr**
   scheme's Test action. Change nothing else.
3. `scripts/verify.sh`. Expect PASS, and the unit-test line to read
   **86 passed, 0 failed** (with no "(from log)").
4. `VERIFY_UI=1 scripts/verify.sh`. Expect the **ios ui tests** step to show
   **2 passed, 0 failed**. The watch UI tests also run in this mode; report
   their result as it is.
5. Write `docs/diag/ios-companion-ui-tests.log`: both VERIFY SUMMARY blocks,
   the names and screenshots-attached count of the iOS UI tests (from the
   `.xcresult` at `build/DerivedData-verify-ios/ios-ui-tests.xcresult`), and
   `=== git state ===` with `git status --porcelain` and
   `git log -1 --format=%H`. If a UI test fails, include its failure message
   and export its screenshots to `docs/diag/ios-companion/uitest-*.png`.
6. Commit the project change, the log and any PNGs
   (`ios-companion: iOS UI test target + exact counts`) and push. Never use
   `--no-verify`.

## Report back
Commit hash, both VERIFY SUMMARY blocks, the UI test results, and every file
you changed with its diff (`project.pbxproj` included).
