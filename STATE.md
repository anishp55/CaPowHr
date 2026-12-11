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

`feature/ios-companion` (calorie-fix merged in at `1eb7cc5`, so one PR
carries both) passed Codex's final `VERIFY_UI=1` run on the merged code (`3f2d5da`) and
is open as PR #1 to `main` (reviewer: PASS WITH NOTES), awaiting the owner's review and merge. Zone data is saved in Fitness (FTP ≈ 91 W zones). Device rides on 2026-12-10 passed: a
watch-only ride with the phone unreachable saved complete (AC28); a ride
started on the watch was already live on the phone when its app was opened;
cutting the link mid-ride (Bluetooth **and** Wi‑Fi off in Settings) showed
"stale" on the phone, it came back live on reconnect, and the saved workout
has no gaps. Earlier: phone-started ride mirrored with HR (2026-12-09),
86/86 unit tests, 3 watch + 2 iOS UI tests. Tag
`ios-companion-verified-2026-12-09` at `e862eee`.

### ✅ Just Completed
- [x] ios-companion device rides (AC27, AC28) and docs: spec Deviations, `decisions.md`, `ARCHITECTURE.md`, `CLAUDE.md` lesson.
- [x] Set up the agent workflow: CLAUDE.md, docs/ (PRD draft, ARCHITECTURE, decisions, specs), verify.sh, hooks, reviewer, /spec /build /ship /drift (PR open).
- [x] Merged PR #15: BLE log capture shares via the share sheet; GitHub upload and bundled token removed.
- [x] Audited repo and full history for sensitive data; rotated the leaked Strava client secret and deleted the remote `ios-companion-strava-wip` branch.
- [x] Merged PR #14: removed the incomplete iOS companion app and WatchConnectivity bridge.
- [x] Fixed App Store Connect ITMS validation failures for the watch-only container.
- [x] Released 2.2.1; tagged `v2.2.1` and the `v2.2` baseline.

### 🚀 Next Steps
- [ ] Owner: review and merge PR #1 (tick Dogfood); then delete `feature/calorie-fix` and `checkpoint/ios-companion-working-e862eee`.
- [x] `/ship ios-companion`: one PR to `main` covering calorie-fix and the companion (Codex runs `VERIFY_UI=1`); then delete `feature/calorie-fix` and `checkpoint/ios-companion-working-e862eee`.
- [ ] Follow-on PR `app-identity`: team, bundle-ID prefix and App Group from `Config/Identity.xcconfig` (tracked defaults = owner's app) with an optional gitignored `Identity.local.xcconfig`; App Group read from Info.plist instead of hard-coded. Own spec (risk paths).
- [ ] Then a PR to the original repo (lmmulcahy/CaPowHr), with upstream's identity in its defaults and the fork-only workflow files left out.
- [ ] New session: `feature/phone-controls` from `feature/ios-companion` (draft ACs in the claude.ai project: `claude/phone-controls-ACs-draft.md`): Pause/Resume/End from the phone, Save/Discard on both, pairing during a phone-started ride, the re-pairing Start-button bug, and the "phone connects to the bike like FITIV" question.
- [ ] Review and edit `docs/PRD.md` (DRAFT; Strava and 3.0 scope questions), then merge the workflow PR.
- [ ] Trial the workflow on a small feature: default the distance unit from the device locale.
- [ ] On a real watch, confirm a full 20-second BLE log shares intact via Messages and Mail.
- [ ] Verify on real hardware: FTMS Control Point handshake.
- [ ] Optional: one real ride with Calories = Apple Watch, then revisit the locked AC3 copy ("Can read near zero on an indoor bike").
- [ ] Report the calorie bug upstream (missing energy read permission; 2.2.1's joules/4184).
- [ ] Decide the rest of the 3.0 scope (incl. keep/remove Strava) and trigger an Xcode Cloud build from `main`.
- [ ] Delete stale local branches: `diag/2.2.1-ble-trace`, `state-refresh-2.2.1-readiness`, `fix/2.2.1-reconnect-and-distance`, `port/2.2.1-ftms-fixes`, `fix/calorie-source-setting`, `ios-companion-strava-wip`, `ble-log-share-sheet`.

### 📋 Backlog / Later
- [ ] Whole-ride BLE logging behind a user-facing debug toggle.
- [ ] `didFailToConnect` fallback retry handling.
- [ ] FTMS resistance/incline control, now that the Control Point handshake exists.
- [ ] Restore local Strava credentials in `Config/Secrets.local.xcconfig` (blanked during the 2.2.1 CI work; secret since rotated).
- [ ] Add SwiftLint to `scripts/verify.sh` (needs approval: new tool).
- [ ] A few XCUITest flows (start → stop → summary) to replace the template UI tests.

### 🛑 Blockers & Known Issues
- Since the App Store build: after the watch app sits in the background overnight, connecting to Grupetto again leaves the Start button disabled until the app is force-quit (`connectedDevices` stays empty). Needs a BLE log captured while stuck. Tracked for phone-controls.
