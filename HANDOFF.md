# HANDOFF — dev: baseline verify after the branch switch (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Results go in
**`docs/diag/dev-baseline-verify.log`**.

## Context
- The fork now works on **`dev`** (formerly `feature/ios-companion`, same
  history; `docs/decisions.md`, 2026-12-10 branch model). Retire your
  `feature/ios-companion` checkout.
- Since your last run (`3f2d5da`), only docs changed. This run is a baseline
  on `dev` before the fork-layer and app-identity work.
- If anything fails, **don't change any file**. Stop and report.

## Steps
1. `git fetch origin` then `git switch dev` (create it tracking `origin/dev`
   if needed). `git status` must be clean. Note the HEAD commit.
2. `scripts/verify.sh --fingerprint`. Expect
   `36c21949a6144db2734807757a1ec9b2a8b2451b`.
3. `VERIFY_UI=1 scripts/verify.sh`. Expect **RESULT: PASS**: unit tests
   **86 passed**, watch ui tests **3 passed**, ios ui tests **2 passed**.
4. Write `docs/diag/dev-baseline-verify.log`: the HEAD commit, the
   fingerprint, the VERIFY SUMMARY block, and `git status` after the run.
5. Commit only that log (`docs: dev baseline verify`) and push to `dev`.
   Report every file you changed, with its diff.
