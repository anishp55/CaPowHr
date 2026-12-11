# HANDOFF — feature/ios-companion: final gate before the PR (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`.
Results go in **`docs/diag/ios-companion-ship-verify.log`**.

## Context
- The owner's device rides (AC27, AC28) passed on 2026-12-10. Claude has
  updated the docs only (spec, `decisions.md`, `ARCHITECTURE.md`,
  `CLAUDE.md` lesson, `STATE.md`). No Swift or test file changed.
- The last full UI run (`docs/diag/ios-companion-ui-tests.log`) was on
  `5ff248f`, **before** calorie-fix was merged in (`1eb7cc5`). This run
  covers the merged code that will go to `main`.
- If anything fails, **don't change any file**. Stop and report.

## Steps
1. `git pull` on `feature/ios-companion`. Note the HEAD commit.
2. `git status` must be clean before you start.
3. `VERIFY_UI=1 scripts/verify.sh` (primary pair, defaults). Expect
   **RESULT: PASS**, unit tests **86 passed, 0 failed**, watch ui tests
   **3 passed**, ios ui tests **2 passed**.
4. Release builds, same as before: `xcodebuild build -configuration Release`
   for scheme `CaPowHr Watch App` (generic watchOS Simulator) and scheme
   `CaPowHr` (generic iOS Simulator). Report pass or fail for each.
5. Write `docs/diag/ios-companion-ship-verify.log`: the HEAD commit, the
   VERIFY SUMMARY block, the two Release build results, and `git status`
   after the run.
6. Commit only that log (`docs: ios-companion ship verify`) and push.
   Report every file you changed, with its diff.
