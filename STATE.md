# CaPowHr
**Last Updated:** 2026-12-11
**Status:** active

### 🎯 Current Phase
2.2.1 is shipped; `main` carries the 3.0 feature set as a pure watch-only app. A
spec-driven, verify-don't-review workflow (specs, locked tests, verify hooks,
independent reviewer) is being set up on `agent-workflow-setup`; the first real
feature will trial `/spec` → `/build` → `/ship`.

`feature/calorie-fix` is done and ready to merge: 41/41 unit tests, simulator
checks (AC21, AC24), and the real-watch ride (AC22, 2026-12-08): 19.6 min at
79.4 W saved 92.0 kcal (power formula 93.0), 11.3 min at 80.0 W saved 54.3
(54.2); active and total calories saved; Move ring went up, not down.
Next: the iPhone companion (`docs/specs/ios-companion-brief.md` on
`feature/ios-companion`).

**Branch model (2026-12-10):** fork work lives on **`dev`** (formerly
`feature/ios-companion`; it already contains calorie-fix). `main` stays
upstream-clean and gets app-only PRs; see `docs/decisions.md`. PR #1 was
closed unmerged for this.

On `dev`, calorie-fix and the iPhone companion are finished: Codex's final
`VERIFY_UI=1` run passed on the merged code (`3f2d5da`: 86 unit, 3 watch UI,
2 iOS UI tests, both Release builds); the independent reviewer gave PASS WITH
NOTES (`docs/specs/ios-companion.pr.md`). Device rides on 2026-12-10 passed:
watch-only ride (AC28), watch-started mirroring, mid-ride disconnect and
recovery, zone data saved in Fitness (FTP ≈ 91 W zones).

### ✅ Just Completed
- [x] ios-companion device rides (AC27, AC28) and docs: spec Deviations, `decisions.md`, `ARCHITECTURE.md`, `CLAUDE.md` lesson.
- [x] Set up the agent workflow: CLAUDE.md, docs/ (PRD draft, ARCHITECTURE, decisions, specs), verify.sh, hooks, reviewer, /spec /build /ship /drift (PR open).
- [x] Merged PR #15: BLE log capture shares via the share sheet; GitHub upload and bundled token removed.
- [x] Audited repo and full history for sensitive data; rotated the leaked Strava client secret and deleted the remote `ios-companion-strava-wip` branch.
- [x] Merged PR #14: removed the incomplete iOS companion app and WatchConnectivity bridge.
- [x] Fixed App Store Connect ITMS validation failures for the watch-only container.
- [x] Released 2.2.1; tagged `v2.2.1` and the `v2.2` baseline.

### 🚀 Next Steps
- [x] Baseline verify on `dev` (`docs/diag/dev-baseline-verify.log`, `df56938`): same fingerprint, 86 unit, 3 watch UI, 2 iOS UI tests, clean tree.
- [x] Owner: `dev` is the default branch on GitHub; `feature/ios-companion`, `feature/calorie-fix` and `checkpoint/ios-companion-working-e862eee` deleted (2026-12-10).
- [x] Fork layer separated on `dev`: fork rules (branches, simulator pair, cross-machine) in `CLAUDE.fork.md`, imported by one `CLAUDE.md` line; `docs/FORK.md` lists every fork-only path and maps slices 1–5 to their paths.
- [x] `app-identity` merged into `dev` (PR #2, 2026-12-11): identity from `Config/Identity.xcconfig` + fork-only `Identity.fork.xcconfig`. Dogfood still open: on the next real ride, check the complication follows a new workout type.
- [ ] Small app-only PRs into `main`; each branch is cut from `main`, verified by Codex (log pushed to `dev`), reviewed, merged into the fork's `main`, then offered upstream (lmmulcahy/CaPowHr) from the same branch, in this order:
  | # | Branch | Contents | Depends on |
  |---|---|---|---|
  | 1 | `app-identity` | Identity from `Config/Identity.xcconfig`; upstream IDs as `main`'s defaults; merged into our `main` (PR #3); upstream PR lmmulcahy/CaPowHr#18 open. Merge `main` into `dev` after upstream decides. (verified: builds and tests with upstream's team and with the Mac's `Identity.local.xcconfig`; log `docs/diag/slice-app-identity-verify.log`) | — |
  | 2 | `calorie-fix` | Power calories, Energy read access, tests, spec; merged into our `main` (PR #4); upstream PR lmmulcahy/CaPowHr#19 open (builds on #18) (45 unit tests, log `docs/diag/slice-calorie-fix-verify.log`) | — |
  | 3 | `verify-tooling` | `verify.sh` exact counts and iOS steps; simulator pair optional, no UDIDs; PR #5 into our `main` open (log `docs/diag/slice-verify-tooling.log`) | — |
  | 4 | `watch-zones` | Custom power zones, live zones, Cycling Power read (one PR with #5) | 2 |
  | 5 | `ios-companion` | iPhone app, mirroring, start from phone, stand-in, UI tests | 1, 3, 4 |
  `app-identity` goes first: once it's on `main`, the Mac's gitignored `Config/Identity.local.xcconfig` (owner's team and prefix) builds every later slice as the owner's app. Ask the maintainer before #5 (reverses their 2026-09-03 watch-only decision). #4 and #5 go as one PR (`watch-zones` + `ios-companion`): the watch's FTP comes only from the iPhone, so zones alone would read "FTP pending". After each upstream merge: Sync fork, merge `main` into `dev`.
- [ ] `feature/mirroring-recovery` from `dev` (spec approved 2026-12-21: retry/probe/WatchConnectivity fallback, phone asks the watch to mirror, watch ride-log file; device findings `docs/diag/mirroring-recovery/findings.txt`). Tests, stubs (red, `2b8ef63`) and implementation pushed; Codex runs red + green overnight, merges `feature/cycling-speed` into `dev`, installs on devices. Then: validate logs, owner locks `MirroringRecoveryTests.swift`, device checks.
- [ ] `feature/effort-score` (stacked on `feature/mirroring-recovery`; spec approved 2026-12-21: FITIV formula, half points, max HR over 12 months). Tests, stubs (red `8bcf9fb`) and implementation pushed; red/green run handed to Codex after mirroring-recovery.
- [ ] `feature/phone-controls` from `dev` (draft ACs: `docs/specs/phone-controls-draft.md`), plus the power-zone colour lag and the mirroring-disconnect known issue.

### 📋 Backlog / Later
- [ ] Next version of the app (new repo, built from this one's lessons): TestFlight distribution from day one (paid program confirmed). A `docs/LESSONS.md` here can seed it.
- [ ] Whole-ride BLE logging behind a user-facing debug toggle.
- [ ] `didFailToConnect` fallback retry handling.
- [ ] FTMS resistance/incline control, now that the Control Point handshake exists.
- [ ] Restore local Strava credentials in `Config/Secrets.local.xcconfig` (blanked during the 2.2.1 CI work; secret since rotated).
- [ ] Add SwiftLint to `scripts/verify.sh` (needs approval: new tool).
- [ ] A few XCUITest flows (start → stop → summary) to replace the template UI tests.

### 🛑 Blockers & Known Issues
- Since the App Store build: after the watch app sits in the background overnight, connecting to Grupetto again leaves the Start button disabled until the app is force-quit (`connectedDevices` stays empty). Needs a BLE log captured while stuck. Tracked for phone-controls.
