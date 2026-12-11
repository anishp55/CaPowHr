# CaPowHr — fork rules (`dev` only)

`CLAUDE.md` imports this file on this fork with its `@CLAUDE.fork.md` line.
This file, like every path in `docs/FORK.md`, stays on `dev` and never goes to
`main` or upstream (lmmulcahy/CaPowHr).

## Branches
- Fork work happens on `dev`; feature branches come off `dev` and merge back
  into it. `main` gets only app-only slices, each from a branch cut from `main`
  (`docs/decisions.md`, 2026-12-10). Keep every fork-only path listed in
  `docs/FORK.md` off those branches, and add any new fork-only path to it.
- PRs into `main` (ours and upstream's) contain only the code, tests and docs the slice needs: no logs,
  screenshots, handoffs or PR drafts, and no links to them (`docs/FORK.md`).

## Simulators
- **All testing uses the primary pair** in `scripts/sim-pair.env` (Apple Watch
  Series 12 46mm + iPhone 13); `verify.sh` and `sim-companion.sh` default to it.
  `sim-companion.sh` takes `SIM_WATCH` / `SIM_PHONE` to override.

## Cross-machine workflow
- **Claude runs only as a cloud session in the owner's browser.** It has no
  Xcode, simulator or device, so it cannot build, run tests or check its own
  code. The owner can't run Claude Code locally (no desktop app, no CLI).
- **Codex on the owner's Mac is the only builder.** It runs `scripts/verify.sh`,
  simulator runs and device installs, following the branch's `HANDOFF.md`
  (rules in `AGENTS.md`). Results come back only through files Codex pushes.
- **Don't commit or push to a branch while Codex is working on it.** Wait for
  its report; two writers on one branch cause conflicts.
- Every `HANDOFF.md` names the `docs/diag/` file Codex must push results to,
  and tells Codex to report every file it changed, with its diff, even when a
  commit was blocked (the pre-commit hook blocks commits while tests are red).
- Red-phase tests and stubs are pushed red (they can't stay uncommitted
  across machines). Note it in the spec's Deviations.
- **Test locking:** never ask the owner to lock tests until Claude has
  validated Codex's red-run log from `docs/diag/`: build passed, every
  pre-existing test passed, each new test failed or passed exactly as predicted
  from the stubs, and nothing changed locally that isn't committed. If anything
  is off, fix it first; don't hand the owner a problem to diagnose. When asking
  for the lock, give (1) a one-line plain-English rule per test mapped to its
  AC, (2) which tests pass on stubs and why that's expected, and (3) the exact
  commands. The owner approves the rules, not the Swift.
- Same standard for any other decision: validate the evidence first, then ask.
