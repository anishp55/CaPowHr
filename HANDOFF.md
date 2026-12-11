# HANDOFF — feature/app-identity: red run (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/app-identity.md` (AC1–AC4). Results go in
**`docs/diag/app-identity-red.log`**.

## Task
Run the build and the unit tests with the new failing tests
(`CaPowHr Watch AppTests/AppIdentityTests.swift`) and the stub
(`CaPowHr Watch App/AppIdentity.swift`). **Don't fix any test or stub, and
don't change any Swift, plist, entitlements or project file.** If the build
fails, stop and report the first errors verbatim.

## Steps
1. `git fetch origin`, then `git switch feature/app-identity` (create it
   tracking `origin/feature/app-identity`). `git status` must be clean.
2. `scripts/verify.sh --fingerprint`. Expect
   `1b5447a47c43efa8ecd2af8c3adfc45d2784b158`.
3. `scripts/verify.sh` (primary pair; never erase a simulator). It's expected
   to **fail** at the unit-test step.
4. `cp .claude/last-verify.log docs/diag/app-identity-red.log`, then append
   `=== AppIdentityTests ===` with every log line naming an `AppIdentityTests`
   test or an `AC1:`–`AC4:` test name (pass/fail and the recorded issue), then
   `=== git state ===` with `git status --porcelain` and
   `git log -1 --format=%H`.
5. Commit only that log (`app-identity: red run log`) and push to
   `feature/app-identity`. Never use `--no-verify`.

## What Claude expects
- Build PASS, ios build PASS.
- Unit tests **87 passed, 3 failed**: all 86 existing tests pass.
- `AppIdentityTests`: 4 tests, **3 fail, 1 passes**:
  - `ac1_readsInfoValue` fails (the stub returns nil).
  - `ac2_unusableValues` passes (nil is the right answer for every case).
  - `ac3_builtAppGroup` and `ac4_samePrefix` fail at their `#require`
    (Info.plist has no `CaPowHrAppGroup` yet).

## Report back
Commit hash, the VERIFY SUMMARY block (or the first errors), every file you
changed with its diff (only the log should appear), and anything that
differs from the above.
