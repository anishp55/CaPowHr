# HANDOFF — slice `verify-tooling` (from `main`): verify the verifier (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` on `dev` first. The work is
on branch **`verify-tooling`** (`d251047`), cut from `main`. Results go in
**`docs/diag/slice-verify-tooling.log` on `dev`**, never on `verify-tooling`.

## Context
`scripts/verify.sh` on this branch is `dev`'s version made generic:
- exact counts from the `.xcresult` bundles (fixes "4 passed" for 3 watch UI tests);
- an iOS app build step (on `main` that's the App Store container);
- iOS UI tests run only if the `CaPowHr iOS UITests` target exists, else `SKIP`;
- `scripts/sim-pair.env` is optional (not on `main`); without it the newest
  runtime's first device is used.

**Change no tracked file on `verify-tooling`.** If the script fails or
misbehaves, stop and report; don't fix it. `Config/Identity.local.xcconfig`
must still exist.

## Steps
1. `git fetch origin`, `git switch verify-tooling` (tracking
   `origin/verify-tooling`). `git status` clean.
2. **Run A, preferred simulators:** copy `dev`'s pair file in, untracked:
   `git show origin/dev:scripts/sim-pair.env > scripts/sim-pair.env`.
   Run `VERIFY_UI=1 scripts/verify.sh`. Expect: destination = the Series 12
   UDID, ios destination = the iPhone 13 UDID; build, ios build, unit tests
   **45 passed, 0 failed** (no "(from log)"), ui tests **3 passed**,
   `ios ui tests: SKIP (no CaPowHr iOS UITests target)`, RESULT PASS.
   Save `.claude/last-verify.log`'s summary block and its two destination lines.
3. **Run B, no pair file:** `rm scripts/sim-pair.env`. Run
   `scripts/verify.sh`. Expect it to pick a watch and an iPhone by itself
   (record the destination lines and which devices those UDIDs are, via
   `xcrun simctl list devices`), unit tests 45 passed, RESULT PASS.
4. `git status --porcelain` must be empty.
5. `git switch dev`, `git pull`. Write `docs/diag/slice-verify-tooling.log`:
   the `verify-tooling` commit tested, run A's and run B's destination lines
   and summary blocks, the device names for run B's UDIDs, and step 4's
   output. Commit only that log on `dev` (`slice verify-tooling: verify log`)
   and push.

## Report back
The commit hash on `dev`, both summary blocks, run B's chosen devices, every
file you changed with its diff (only the log), and anything that differed.
