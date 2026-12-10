# HANDOFF — feature/ios-companion: green run + screenshots for zone colours and graphs (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(AC34–AC36). Results go in:
- **`docs/diag/ios-companion-chart-green.log`** (verify)
- **`docs/diag/ios-companion-demo.log`**, **`-ride.log`** and their PNGs in
  **`docs/diag/ios-companion/`** (written by the script)

## Context
`IOSCompanionChartTests` is locked. Claude has implemented the colour scales
and graph history, and replaced the phone's zone bars with zone-coloured
line graphs. The demo feed now varies power and HR so the graphs change
colour. If the build fails or a test fails, **don't change any Swift or
test file**: stop and report the first errors verbatim.

## Steps
1. `git pull` on `feature/ios-companion`.
2. `scripts/verify.sh` (primary pair; never erase a simulator). Expect PASS:
   build, ios build, **86 unit tests** (74 + 12). Copy the log to
   `docs/diag/ios-companion-chart-green.log` and append `=== git state ===`
   with `git status --porcelain` and `git log -1 --format=%H`.
3. If verify passed: `scripts/sim-companion.sh demo`, then
   `scripts/sim-companion.sh ride`. Ask the owner to tap Allow for Health on
   both simulators if needed.
4. Commit the verify log, both scenario logs and the PNGs
   (`ios-companion: chart green run + screenshots`) and push. Never use
   `--no-verify`.

## What Claude expects
- **demo** screenshots: a power graph under the watts, with the line changing
  colour across zones (gray/blue/green/yellow/orange), and an HR graph that
  switches between blue (Z1) and cyan (Z2). The zone label ("Z3" etc.)
  sits beside each big number in its zone colour. The Run frame shows speed
  with no power graph, and the line resumes after the 5 s gap, with a break.
- **ride** (stand-in transport, 150 W, FTP 200): the power graph is a
  steady blue (Z2) line growing from the left. HR shows "--" with an empty
  graph (the simulator has no heart rate).

## Report back
Commit hash, the VERIFY SUMMARY block (or first errors), each
SIM-COMPANION SUMMARY block, and every file you changed with its diff (only
`docs/diag/` should appear).
