# HANDOFF — slice `calorie-fix` (from `main`): Health prompt text + verify (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` on `dev` first. The work is
on branch **`calorie-fix`**, cut from `main` (which now has `app-identity`).
Spec on that branch: `docs/specs/calorie-fix.md`. Results go in
**`docs/diag/slice-calorie-fix-verify.log` on `dev`**, never on `calorie-fix`.

## Context
`calorie-fix` (`6f9edb5`) carries the same calorie code and tests that were
verified and ridden on `dev`, on top of `main`. One project change is left:
the watch's Health read prompt must mention energy, since the app now reads
Active and Basal Energy.

**Allowed scope on `calorie-fix`:** `CaPowHr.xcodeproj/project.pbxproj`, in
Xcode, not by hand. Change no other tracked file.

## Steps
1. `git fetch origin`, `git switch calorie-fix` (tracking
   `origin/calorie-fix`). `git status` clean. `Config/Identity.local.xcconfig`
   (your local identity file) must still exist.
2. **In Xcode:** target `CaPowHr Watch App`, Build Settings, Debug and Release:
   `INFOPLIST_KEY_NSHealthShareUsageDescription` =
   `CaPowHr reads your heart rate and energy during indoor workouts to show them and your calories.`
3. `git diff CaPowHr.xcodeproj/project.pbxproj`: exactly 2 changed lines
   (that setting, Debug and Release).
4. `VERIFY_DEST=id=<primary watch UDID from dev's scripts/sim-pair.env> VERIFY_UI=1 scripts/verify.sh`.
   Expect RESULT: PASS, unit tests **45 passed** (27 on `main` + 18
   `CalorieFixTests`), watch UI tests passing.
5. Commit only `project.pbxproj` on `calorie-fix`
   (`Watch Health prompt mentions energy`) and push.
6. `git switch dev`, `git pull`. Write `docs/diag/slice-calorie-fix-verify.log`:
   the `calorie-fix` commit you pushed, the VERIFY SUMMARY block, the pbxproj
   diff, `git status --porcelain`. Commit only that log on `dev`
   (`slice calorie-fix: verify log`) and push.

## Report back
Both commit hashes, the VERIFY SUMMARY block, every file you changed with its
diff, and anything Xcode did that this didn't ask for.
