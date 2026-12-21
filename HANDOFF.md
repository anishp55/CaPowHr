# HANDOFF — feature/mirroring-recovery: red run (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/mirroring-recovery.md`. Results go in
**`docs/diag/mirroring-recovery-red.log`** on this branch.

## Task
Build and run the unit tests with the new failing tests
(`CaPowHr Watch AppTests/MirroringRecoveryTests.swift`) and the stubs
(`Shared/MirroringRecoveryPolicy.swift`, `Shared/MirroringRequest.swift`,
`Shared/RideLogStore.swift`, `CompanionRideState.mirroredSessionArrived` in
`Shared/CompanionRideState.swift`). **Don't fix any test or stub, and don't
change any Swift, plist, entitlements or project file.** If the build fails,
stop and report the first errors verbatim.

## Steps
1. `git fetch origin`, then `git switch feature/mirroring-recovery` (tracking
   `origin/feature/mirroring-recovery`). `git status` must be clean.
2. `scripts/verify.sh` (primary pair; never erase a simulator). It's expected
   to **fail** at the unit-test step.
3. `cp .claude/last-verify.log docs/diag/mirroring-recovery-red.log`, then
   append `=== MirroringRecoveryTests ===` with every log line naming a
   `MirroringRecoveryTests` test (pass/fail and each recorded issue), then
   `=== git state ===` with `git status --porcelain` and
   `git log -1 --format=%H`.
4. Commit only that log (`mirroring-recovery: red run log`) and push to
   `feature/mirroring-recovery`. Never use `--no-verify`. If the pre-commit
   hook blocks the commit, report that with the diff of every file you changed.

## What Claude expects
- Build PASS, ios build PASS.
- Unit tests **92 passed, 22 failed**: all 90 existing tests pass.
- `MirroringRecoveryTests`: 24 tests, **22 fail, 2 pass**:
  - `ac7_newRide` passes (the stub starts a new ride, which is right from idle or ended).
  - `ac7a_phoneRequestWithoutRide` passes (doing nothing is right with no ride).
  - Every other test fails (the stubs return no effects, never report mirroring or fallback, encode nothing and log nothing).

## Report back
Commit hash, the VERIFY SUMMARY block (or the first errors), every file you
changed with its diff (only the log should appear), and anything that
differs from the above.
