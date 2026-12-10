# HANDOFF — feature/ios-companion: debug-only virtual bike (Quick Path, Codex)

Read `AGENTS.md` and `CLAUDE.md` first. Results go in
**`docs/diag/virtualbike-debug-only.log`**.

## Change
`CaPowHr Watch App/VirtualBike.swift` (the calorie-fix simulator bike and
scripted ride settings) is now wrapped in `#if DEBUG`, so Release builds
don't contain it. Every use of it was already debug-only. No behaviour
changes in Debug.

## Steps
1. `git pull` on `feature/ios-companion`.
2. `scripts/verify.sh` (primary pair; never erase a simulator). Expect PASS:
   build, ios build, 86 unit tests (the calorie-fix virtual bike tests
   included).
3. Check that **Release** still builds, for both schemes:
   ```
   xcodebuild -project CaPowHr.xcodeproj -scheme "CaPowHr Watch App" -configuration Release \
     -destination 'generic/platform=watchOS Simulator' -derivedDataPath build/DerivedData-release build
   xcodebuild -project CaPowHr.xcodeproj -scheme CaPowHr -configuration Release \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath build/DerivedData-release build
   ```
   Simulator destinations avoid signing.
4. Write `docs/diag/virtualbike-debug-only.log`: the VERIFY SUMMARY block,
   the last 20 lines of each Release build (or its first errors), and
   `=== git state ===` with `git status --porcelain` and
   `git log -1 --format=%H`.
5. Commit the log (`VirtualBike debug-only: verify + release builds`) and
   push. Never use `--no-verify`. If anything fails, don't fix Swift: stop
   and report the first errors.

## Report back
Commit hash, the VERIFY SUMMARY, both Release build results, and every file
you changed with its diff (only the log should appear).
