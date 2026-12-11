# CaPowHr — agent rules (Codex and other non-Claude agents)

This fork is worked on by two agents:

- **Claude** (cloud session) writes specs, tests and code and pushes them to
  feature branches. It cannot run Xcode, so nothing it pushes has been built.
- **Codex** (the owner's Mac) builds, runs the verify gate, fixes compile
  errors, and does Xcode-only work (signing, targets, capabilities).

The owner reviews and merges every PR. Neither agent merges.

## Read first
`CLAUDE.md` is the rulebook for this repo and applies to every agent, not just
Claude. Follow it: commands, architecture boundaries, change rules, risk paths,
testing rules and lessons. The points below restate the ones that matter most
for Codex, plus Codex-specific rules.

On `dev`, `CLAUDE.md` pulls in `CLAUDE.fork.md` with an `@CLAUDE.fork.md`
line. That is a Claude Code import, so read `CLAUDE.fork.md` yourself: it
holds this fork's branch, simulator and cross-machine rules. `docs/FORK.md`
lists the fork-only paths that never go to `main`.

## Every session
1. `git pull` on the branch you were asked to work on.
2. If the branch has a `HANDOFF.md`, follow it exactly. It names the task, the
   allowed scope, and what to report back.
3. First time on this Mac: run `scripts/setup.sh` (installs `.githooks/`).

## Hard rules
- **Verify gate:** `scripts/verify.sh` must pass before you push. Paste the
  `=== VERIFY SUMMARY ===` block from `.claude/last-verify.log` into your report.
- **Never** use `--no-verify` or change `core.hooksPath`.
- **Never** edit files listed in `.claude/test-lock`, and never run
  `scripts/lock-tests.sh` / `scripts/unlock-tests.sh`. Only the owner does.
- **Never** weaken, delete or skip a test assertion to get a green run. If a
  test looks wrong, stop and say so.
- **Compile-fix scope:** when a `HANDOFF.md` says "fix compile errors only",
  change only what the compiler requires. Do not change behaviour, rename
  things, refactor, or "improve" code. If a fix would change behaviour, stop
  and report it instead.
- **Don't hand-edit `project.pbxproj`.** Make project changes in Xcode
  (folder-synced groups pick up new files on disk automatically).
- Stage only files you changed. Never commit `Config/Secrets.local.xcconfig`
  or anything else with credentials.
- Push to the same branch you pulled. Don't create, merge or delete other
  branches unless `HANDOFF.md` says to.

## Reporting back
End every session with a short report the owner can paste to Claude:
- branch and final commit hash
- verify summary block (or the first errors, if it failed)
- every file you changed and why, one line each
- anything you were unsure about or refused to do
