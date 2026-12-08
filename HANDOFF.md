# HANDOFF — feature/calorie-fix, red phase (for Codex, then the owner)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/calorie-fix.md`.

## What's on the branch
- `CaPowHr Watch AppTests/CalorieFixTests.swift`: acceptance tests AC1–AC11
  and AC18 (pure types only).
- Red-phase **stubs** so the tests compile and fail on assertions:
  `PowerEnergyAccumulator.swift` and `VirtualBike.swift` (new),
  `EnergyOwnership.swift` (`.powerEstimate`, `allowsPowerOwnership`,
  `applyPower`), `AppSettings.swift` (`CalorieSource.power`, `resolve`).
  Nothing is wired into the app yet.

## Codex steps
1. `git checkout feature/calorie-fix && git pull`.
2. Run `scripts/verify.sh`. **Expected: it fails.** The build must succeed,
   every pre-existing test must pass, and the new `CalorieFixTests` tests
   should fail.
3. If the **build** fails: fix compile errors only, in the stubs or the test
   file's syntax. Don't change any test's assertions or expected values. Push
   the fix with a message starting `calorie-fix: red-phase compile fix`.
4. Don't commit anything else. Report:
   - which `CalorieFixTests` tests failed and which (if any) passed
     (a passing new test is suspicious; list it)
   - any pre-existing test that failed (that would be a real problem)
   - the verify summary block

## Owner: review and lock
1. Read the test names and assertions in `CalorieFixTests.swift`. They are
   the acceptance criteria in code.
2. If you're happy with them, lock them in Terminal at the repo root:
   `scripts/lock-tests.sh "CaPowHr Watch AppTests/CalorieFixTests.swift"`
3. Commit just the lock line and push:
   `git add .claude/test-lock && git commit -m "calorie-fix: lock acceptance tests" && git push`
4. Tell Claude the tests are locked. Implementation (tasks 2–6) starts then.
