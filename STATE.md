# CaPowHr
**Last Updated:** 2026-12-10 (evening)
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
- [ ] Owner: make `dev` the default branch on GitHub; delete `feature/ios-companion` (identical to `dev`), `feature/calorie-fix` and `checkpoint/ios-companion-working-e862eee` (both contained in `dev`). Tell Codex to `git fetch && git switch dev`.
- [ ] Separate the fork layer on `dev`: move the cross-machine rules out of `CLAUDE.md` into their own file (imported with one line); write `docs/FORK.md` listing every fork-only path.
- [ ] `app-identity` spec and build (branch off `dev`): team, bundle-ID prefix and App Group from `Config/Identity.xcconfig` with an optional gitignored `Identity.local.xcconfig`; App Group read from Info.plist. `dev` defaults to the owner's app, `main` to upstream's.
- [ ] Small app-only PRs into `main`, each verified by Codex and reviewed: calorie-fix, app-identity, verify/simulator tooling, companion. Then offer them upstream, calorie-fix first; ask the maintainer about an iPhone companion before that PR (it reverses their 2026-09-03 decision).
- [ ] TestFlight build for the Apple Watch Ultra (no Developer Mode): paid program confirmed; needs an App Store Connect record for `com.anishp55.CaPowHr`, then Codex archives and uploads. After app-identity.
- [ ] `feature/phone-controls` from `dev` (draft ACs in the claude.ai project: `claude/phone-controls-ACs-draft.md`), plus the power-zone colour lag and the mirroring-disconnect known issue.

### 📋 Backlog / Later
- [ ] Whole-ride BLE logging behind a user-facing debug toggle.
- [ ] `didFailToConnect` fallback retry handling.
- [ ] FTMS resistance/incline control, now that the Control Point handshake exists.
- [ ] Restore local Strava credentials in `Config/Secrets.local.xcconfig` (blanked during the 2.2.1 CI work; secret since rotated).
- [ ] Add SwiftLint to `scripts/verify.sh` (needs approval: new tool).
- [ ] A few XCUITest flows (start → stop → summary) to replace the template UI tests.

### 🛑 Blockers & Known Issues
- Since the App Store build: after the watch app sits in the background overnight, connecting to Grupetto again leaves the Start button disabled until the app is force-quit (`connectedDevices` stays empty). Needs a BLE log captured while stuck. Tracked for phone-controls.
