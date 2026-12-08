# HANDOFF — feature/ios-companion, red run (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(plan task 1). Results go in **`docs/diag/ios-companion-red.log`**.

## Task
Build and run the unit tests with the new failing tests and stubs. **Don't fix
any test or stub.** The new tests are supposed to fail; this run proves they
compile and fail the way Claude predicted.

Allowed changes: **none to Swift or project files.** If the build fails, stop
and report the first errors. Don't fix them, not even compile errors; Claude
fixes them from the log.

## Steps
1. `git pull` on `feature/ios-companion`. Run `scripts/setup.sh` if this is a
   new clone.
2. `scripts/verify.sh` (same watch simulator as before; **don't erase it**).
   It is expected to **fail** at the unit-test step.
3. `cp .claude/last-verify.log docs/diag/ios-companion-red.log`
4. Append the output of `git status --porcelain` and `git log -1 --format=%H`
   to the end of that log file, under a line `=== git state ===`.
5. Commit only that log (`ios-companion: red run log`) and push. The
   pre-commit hook skips non-Swift commits. Never use `--no-verify`.

## What Claude expects (so you know a surprise when you see one)
- The build succeeds, including the iOS `CaPowHr` target, which also compiles
  the new `Shared/` files.
- All 41 pre-existing tests pass.
- In `IOSCompanionTests`, 33 tests: **26 fail, 7 pass.** The passing ones are
  `ac2_malformed`, `ac2_otherVersions`, `ac9_pending`, `ac11_tooShort`,
  `ac12_badData`, `ac12_absentOrUnreadable` and `ac19_others`. They check for
  "nil" or "nothing", which is what the stubs return.

## Report back
- Branch and final commit hash.
- The `=== VERIFY SUMMARY ===` block, or the first build errors.
- Every file you changed, with its diff. Only the log file should appear.
- Anything that differed from the expectations above.
