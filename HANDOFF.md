# HANDOFF — feature/ios-companion: iPhone app build + simulator runs (Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Spec: `docs/specs/ios-companion.md`
(plan tasks 9–11, checks AC25, AC26, AC29, AC30, AC32). Results go in:
- **`docs/diag/ios-companion-phone-verify.log`** (verify)
- **`docs/diag/ios-companion-demo.log`**, **`-ride.log`**, **`-phone-start.log`**
  and the PNGs in **`docs/diag/ios-companion/`** (written by the script)

## Context
Claude wrote the iPhone app without a compiler: mirroring handler, start
screen (Ride/Run/Walk/Row → `startWatchApp`), ride screen, Health reads and
FTP for the zone context, a DEBUG demo feed, and
`scripts/sim-companion.sh`. No project settings change in this round.

If the build fails, **don't fix Swift or the script**: stop and report the
first errors verbatim. Claude fixes them.

## Steps
1. `git pull` on `feature/ios-companion`.
2. `scripts/verify.sh` (usual watch simulator; don't erase it). Expect PASS:
   build, ios build, 74 unit tests. Copy `.claude/last-verify.log` to
   `docs/diag/ios-companion-phone-verify.log` and append `=== git state ===`
   with `git status --porcelain` and `git log -1 --format=%H`.
3. If verify passed, run the simulator script three times, in this order:
   ```
   scripts/sim-companion.sh demo
   scripts/sim-companion.sh ride
   scripts/sim-companion.sh phone-start
   ```
   It uses the first paired iPhone + watch simulator pair, or
   `SIM_PHONE=<udid> SIM_WATCH=<udid>` (it pairs them if needed). **Never
   erase a simulator.** It builds the iOS scheme (which embeds the watch
   app), installs both, records logs and screenshots, and prints a
   `=== SIM-COMPANION SUMMARY ===` block.
   - **Health prompts:** if the script says `simctl privacy` can't grant
     Health, ask the owner to open CaPowHr once on each simulator and tap
     Allow, then rerun that scenario.
   - A run that ends in `result: TIMEOUT` is still a result: keep its log
     and go on to the next scenario.
4. Commit the verify log, the three scenario logs and the PNGs
   (`ios-companion: phone verify + simulator runs`) and push. Never use
   `--no-verify`.

## What Claude expects
- **demo:** `companion demo feed started` / `ended`, `result: DONE`, and
  phone screenshots showing 215 W with Z3, 142 bpm with Z2, a "Waiting for
  watch…" frame, a Run frame led by speed, then "Ride ended" (whichever of
  those the 30 s screenshots happen to catch).
- **ride:** phone `zone context sent: … ftp=200`; watch `zone context stored`
  and `power zone status: custom(ftpWatts: 200.0)`,
  `custom power zones set: [110, 150, 180, 210, 240, 300]`,
  `mirroring started`, about 180 `sent snapshot`; phone
  `mirrored session received` and about 180 `received snapshots`.
- **phone-start:** phone `startWatchApp indoorCycle: success=true`; watch
  `start request: indoorCycle`, then the same as **ride**.
- **The big unknown:** whether the simulators mirror at all. If the watch
  logs `send failed` / `Remote device is unreachable` with the iPhone app
  running, that's a finding, not a failure: report it.

## Report back
- Final commit hash; the `=== VERIFY SUMMARY ===` block or the first errors.
- Each scenario's `=== SIM-COMPANION SUMMARY ===` block.
- Every file you changed, with its diff (there should be none outside
  `docs/diag/`).
- Anything unexpected, including whether you had to ask the owner to tap Allow.
