# HANDOFF — ride-zone-bars: round 5 (Apple sizing, total time per zone, backlog skip) (Codex)

## Round 5 (do this; branch head is the commit after d70facb)
The owner rides again soon. In order, without asking:
1. `git fetch origin`, `git switch feature/ride-zone-bars`, `git pull`. Clean status.
2. Red check: `git switch --detach a512f35`, `scripts/verify.sh`. Expected to **fail**:
   unit tests **141 passed, 4 failed**; the failures are exactly
   `ac1_totalPerZone`, `ac1_noZone`, `ac8_backlog`, `ac8_newestOfBatch`.
   Save the log to `/tmp/ride-zone-bars-round5-red.log`. `git switch feature/ride-zone-bars`.
3. `VERIFY_UI=1 scripts/verify.sh` at the branch head. Expect PASS: unit **146 passed** (round 5 plus the 15-minute ride test `ac1_fifteenMinuteRide`),
   watch UI 3, iOS UI 2. Compile-fix rules as in Part C below (add
   `CaPowHr/CompanionDemoFeed.swift`). If anything fails, don't install; report it.
4. If it passes: install in place on iAKP14 and S12 and tell the owner right away.
5. Retake the three screenshots, save the green log as
   `docs/diag/ride-zone-bars-round5.log` and the red one as
   `docs/diag/ride-zone-bars-round5-red.log`, update the device-install log,
   commit only those files, push.

## Round 4 (done; superseded by round 5)

## Round 3 (done)

## Round 2 (done)
The owner rides soon. In order, without asking:
1. `git fetch origin`, `git switch feature/ride-zone-bars`, `git pull`. Clean status.
2. `VERIFY_UI=1 scripts/verify.sh`. Expect PASS: unit **143 passed**, watch UI 3, iOS UI 2.
   Compile-fix rules as in Part C below (add `CaPowHr/CompanionDemoFeed.swift` to the list).
3. If it passes: install in place on iAKP14 and S12 (as Part E) and tell the owner.
4. Then retake the three screenshots (Part C step 4), overwrite
   `docs/diag/ride-zone-bars/*.png`, save the verify log as
   `docs/diag/ride-zone-bars-round2.log`, update
   `docs/diag/ride-zone-bars-device-install.log`, commit only those files, push.
If step 2 fails, don't install; report the failure.

# Round 1 (done)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/ride-zone-bars.md`. This branch is stacked on
`feature/effort-score`. Work through the parts in order without asking,
push results as you go, and record anything that fails.

Rules: never edit any test file (`RideZoneDisplayTests.swift`, the locked
`CaPowHr iOS UITests/CompanionUITests.swift` included) or weaken a test; code
changes only as Part C allows; never `--no-verify`; never erase a simulator;
primary pair only.

## Part A — sync
1. `git fetch origin`, `git switch feature/ride-zone-bars`, `git pull`. Clean status.
2. `git merge --no-edit origin/feature/effort-score` (brings the test-lock
   commit if the owner pushed one). If it conflicts, `git merge --abort` and stop.
3. Push if the merge made a commit.

## Part B — red run (tests + stubs) at `954a49c`
1. `git switch --detach 954a49c`; `scripts/verify.sh`. Expected to **fail** at
   unit tests: build PASS, ios build PASS, unit tests **135 passed, 8 failed**.
   Of the 9 `RideZoneDisplayTests`, only `ac6_snapshotCompatible` passes (the
   new snapshot fields are real; everything else is stubbed).
2. Save `.claude/last-verify.log` plus every `RideZoneDisplayTests` line to
   `/tmp/ride-zone-bars-red.log`. `git switch feature/ride-zone-bars`.

## Part C — green run at the branch head
1. `VERIFY_UI=1 scripts/verify.sh`. Expect PASS: unit tests **143 passed, 0
   failed**; watch UI tests 3 passed; iOS UI tests 2 passed (the locked
   `testAC31_demoRideScreens` must pass: it checks the new bars through
   `hero.graph`, `hr.graph`, `hero.zone`, `hr.zone`, `hero.value`, `hr.value`).
2. **If the build fails:** fix compile errors only, only in
   `Shared/ZoneTimer.swift`, `Shared/ZoneBarModel.swift`,
   `Shared/CompanionFormatter.swift`, `Shared/LiveRideSnapshot.swift`,
   `CaPowHr Watch App/WorkoutManager.swift`, `CaPowHr Watch App/CompanionSender.swift`,
   `CaPowHr Watch App/WorkoutStatsTracker.swift`, `CaPowHr/PhoneViews.swift`,
   `CaPowHr/CompanionSession.swift`, `CaPowHr/ZoneContextPublisher.swift`,
   `CaPowHr/CaPowHrPhoneApp.swift`. Only what the compiler requires. Commit as
   `ride-zone-bars: compile fixes`.
3. **If a unit or UI test fails:** change no code; record each failure with its
   message and skip Part E.
4. Copy the iOS UI test's `live-cycling` and `run` screenshots to
   `docs/diag/ride-zone-bars/` (PNG). Also capture one landscape screenshot:
   launch the iOS app on the simulator with the demo feed (the same launch
   arguments the UI test uses), rotate the simulator to landscape
   (Device → Rotate Left), wait for a live cycling screen and save it as
   `docs/diag/ride-zone-bars/landscape-cycling.png`. If you can't, say why.
5. Save the verify log plus every `RideZoneDisplayTests` line to
   `/tmp/ride-zone-bars-green.log`.

## Part D — push the logs
Copy both `/tmp` logs to `docs/diag/ride-zone-bars-red.log` and
`docs/diag/ride-zone-bars-green.log`, add `=== git state ===`
(`git status --porcelain`, `git log -3 --format='%H %s'`) to the green log,
commit only those files and the screenshots
(`ride-zone-bars: red and green run logs`), push.

## Part E — device install (only if Part C passed)
Install the Debug build of this branch's head in place on iAKP14 and S12, as
in `docs/diag/effort-score-device-install.log`. If the devices can't be
reached, record why. Write `docs/diag/ride-zone-bars-device-install.log`,
commit only that file, push.

## Report back
VERIFY SUMMARY blocks for B and C; any test that didn't do what's expected,
with its message; every file you changed with its diff; whether the
screenshots and Part E were done; final commit hash.
