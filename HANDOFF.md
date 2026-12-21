# HANDOFF — overnight: merge speed into dev, mirroring-recovery red + green runs, device install (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/mirroring-recovery.md`. The owner is asleep: work through every
part below in order without asking, and push results as you go. If a part
fails, record it and continue with the next part unless it says to stop.

Rules for this run:
- Never edit `CaPowHr Watch AppTests/MirroringRecoveryTests.swift` or any
  other test file, even if a test fails. Never weaken a test.
- Only Part C allows code changes, and only compile-error fixes (see there).
- Never use `--no-verify`. Never erase a simulator. Primary pair only.

## Part A — merge `feature/cycling-speed` (PR #6) into `dev` (owner's request)
1. `git fetch origin`, `git switch dev`, `git pull`. `git status` clean.
2. `git merge --no-ff origin/feature/cycling-speed -m "Merge feature/cycling-speed (PR #6) into dev"`.
   Expected: no conflicts. If there are any, `git merge --abort`, record it, skip to Part B.
3. The merge brings in cycling-speed's finished `HANDOFF.md`: `git rm HANDOFF.md`,
   commit `Remove finished cycling-speed handoff`.
4. `scripts/verify.sh`. Expect PASS, unit tests **98 passed, 0 failed**.
5. If PASS: `git push origin dev`. If FAIL: don't push dev; record the first errors.

## Part B — red run (tests + stubs) at `2b8ef63`
1. `git switch feature/mirroring-recovery`, `git pull`. Then `git switch --detach 2b8ef63`.
2. `scripts/verify.sh`. Expected to **fail** at unit tests:
   build PASS, ios build PASS, unit tests **100 passed, 22 failed** (all 98
   existing tests pass; of the 24 `MirroringRecoveryTests`, only
   `ac7_newRide` and `ac7a_phoneRequestWithoutRide` pass).
3. Save `.claude/last-verify.log` plus every log line naming a
   `MirroringRecoveryTests` test (pass/fail and each recorded issue) to
   `/tmp/mirroring-recovery-red.log`.
4. `git switch feature/mirroring-recovery`.

## Part C — green run (implementation) at the branch head
1. `scripts/verify.sh`. Expect PASS, unit tests **122 passed, 0 failed**.
2. **If the build fails:** fix compile errors only, and only in these files:
   `Shared/MirroringRecoveryPolicy.swift`, `Shared/MirroringRequest.swift`,
   `Shared/RideLogStore.swift`, `Shared/CompanionRideState.swift`,
   `Shared/CompanionMessageTransport.swift`, `CaPowHr Watch App/MirroringLog.swift`,
   `CaPowHr Watch App/HealthKitManager.swift`, `CaPowHr Watch App/WorkoutManager.swift`,
   `CaPowHr Watch App/ZoneContextReceiver.swift`, `CaPowHr Watch App/AppDelegate.swift`,
   `CaPowHr Watch App/SettingsView.swift`, `CaPowHr/CompanionSession.swift`,
   `CaPowHr/ZoneContextPublisher.swift`, `CaPowHr/CaPowHrPhoneApp.swift`,
   `CaPowHr/PhoneViews.swift`. Change only what the compiler requires; no
   behaviour changes. Rerun verify. Commit the fixes as
   `mirroring-recovery: compile fixes` (the pre-commit hook runs verify).
3. **If any unit test fails:** don't change any code. Record each failure
   with its message, skip Part E, and go on to Part D.
4. If unit tests pass: `VERIFY_UI=1 scripts/verify.sh`. Expect PASS with the
   existing watch and iOS UI tests passing. Record the result either way.
5. Save the verify log(s) plus every `MirroringRecoveryTests` line to
   `/tmp/mirroring-recovery-green.log`.

## Part D — push the logs
1. Copy `/tmp/mirroring-recovery-red.log` and `/tmp/mirroring-recovery-green.log`
   to `docs/diag/` and add `=== git state ===` (`git status --porcelain`,
   `git log -3 --format='%H %s'`) to the green log.
2. Commit only those two files (`mirroring-recovery: red and green run logs`)
   and push to `feature/mirroring-recovery`.

## Part E — device install (only if Part C's unit tests passed)
Install the Debug build of the branch head in place on iAKP14 and S12, the
same way as `docs/diag/ios-companion-device-install.log` (no uninstall, no
signing or project changes). The devices may be locked or asleep: if an
install can't run, record why and stop this part. Record the installed
bundle IDs, versions and the commit in `docs/diag/mirroring-recovery-device-install.log`,
commit only that file, push to `feature/mirroring-recovery`.

## Report back (for the owner to paste to Claude)
- Part A: merge commit hash on `dev` and its verify summary, or what failed.
- Parts B and C: both VERIFY SUMMARY blocks; any test that didn't do what's
  expected above, with its message.
- Every file you changed, with its diff (compile fixes and logs only).
- Part E: installed or not, and why.
- Final commit hashes on `dev` and `feature/mirroring-recovery`.
