# HANDOFF — feature/app-identity: project wiring + green run (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` first. Spec:
`docs/specs/app-identity.md` (task 3; AC5–AC9). Results go in
**`docs/diag/app-identity-green.log`**.

## Context
Claude has pushed the Swift, Info.plist, entitlements and config changes:
`Config/Identity.xcconfig` (upstream defaults), `Config/Identity.fork.xcconfig`
(owner's team and prefix), `$(CAPOWHR_APP_GROUP)` in both entitlements and both
Info.plists. The project doesn't use the config yet, so the app currently
builds with an empty App Group. Your job: point the project at the config.

**Allowed scope:** `CaPowHr.xcodeproj/project.pbxproj` (in Xcode, not by hand)
and the log. Don't change any other file. Don't touch the Signing &
Capabilities tab (it would write literal values over the variables). If
something only works by changing another file, stop and report.

## Steps
1. `git fetch origin`, `git switch feature/app-identity`, `git pull`.
   `git status` must be clean. Note HEAD.
2. **In Xcode:**
   a. Add `Config/Identity.xcconfig` to the project next to
      `Secrets.xcconfig` (no target membership). Don't add
      `Identity.fork.xcconfig`; the first file includes it.
   b. Project `CaPowHr` → Info → Configurations: base the **project** row of
      Debug and Release on `Identity`. Leave every target's base as it is
      (watch app and iPhone app stay on `Secrets`).
   c. For each of the six targets, Debug and Release: in Build Settings,
      delete the target-level `DEVELOPMENT_TEAM` (select the row, press
      Delete), so it shows the inherited `5PR69DX6MH`.
   d. Set `PRODUCT_BUNDLE_IDENTIFIER` (Debug and Release):

      | Target | Value |
      |---|---|
      | CaPowHr | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr` |
      | CaPowHr Watch App | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr.watchkitapp` |
      | CaPowHrComplicationsExtension | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr.watchkitapp.complications` |
      | CaPowHr Watch AppTests | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr-Watch-AppTests` |
      | CaPowHr Watch AppUITests | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr-Watch-AppUITests` |
      | CaPowHr iOS UITests | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr-iOS-UITests` |

   e. CaPowHr Watch App, Debug and Release:
      `INFOPLIST_KEY_WKCompanionAppBundleIdentifier` =
      `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr`.
3. `git diff CaPowHr.xcodeproj/project.pbxproj` must show only: the new
   file reference and its group entry, `baseConfigurationReference` on the
   two project-level configurations, 12 removed `DEVELOPMENT_TEAM` lines,
   12 `PRODUCT_BUNDLE_IDENTIFIER` lines and 2
   `INFOPLIST_KEY_WKCompanionAppBundleIdentifier` lines. Anything else: undo
   it, or report it.
4. `VERIFY_UI=1 scripts/verify.sh`. Expect **RESULT: PASS**: unit tests
   **90 passed** (86 + 4 `AppIdentityTests`), watch ui tests **3 passed**,
   ios ui tests **2 passed**.
5. Write `docs/diag/app-identity-green.log`: HEAD, the VERIFY SUMMARY block,
   the pbxproj diff from step 3, then the outputs below, each under a
   `=== ACn ===` header.
   - `ids` = this loop (used by AC5–AC7):
     ```
     ids() { for c in Debug Release; do for t in "CaPowHr" "CaPowHr Watch App" "CaPowHrComplicationsExtension" "CaPowHr Watch AppTests" "CaPowHr Watch AppUITests" "CaPowHr iOS UITests"; do echo "== $t ($c)"; xcodebuild -project CaPowHr.xcodeproj -target "$t" -configuration "$c" -showBuildSettings 2>/dev/null | grep -E '^ +(DEVELOPMENT_TEAM|PRODUCT_BUNDLE_IDENTIFIER|CAPOWHR_APP_GROUP|INFOPLIST_KEY_WKCompanionAppBundleIdentifier) = '; done; done; }
     ```
   - **AC5:** `ids`. Then the processed entitlements and Info.plists from
     the verify build:
     `find build/DerivedData-verify -name '*.xcent' | grep -E 'CaPowHr Watch App|Complications' | while read -r f; do echo "== $f"; plutil -p "$f"; done`
     and `CaPowHrAppGroup` from
     `build/DerivedData-verify/Build/Products/Debug-watchsimulator/CaPowHr Watch App.app/Info.plist`
     and from its `PlugIns/CaPowHrComplicationsExtension.appex/Info.plist`
     (`/usr/libexec/PlistBuddy -c 'Print :CaPowHrAppGroup' <plist>`).
     Expect team `5PR69DX6MH`, `com.anishp55.*` IDs, companion ID
     `com.anishp55.CaPowHr`, App Group `group.com.anishp55.CaPowHr` everywhere.
   - **AC6:** `mv Config/Identity.fork.xcconfig /tmp/`, `ids`, then
     `mv /tmp/Identity.fork.xcconfig Config/`. Expect `UX8Q7W992R`,
     `com.MulcahyHeavyIndustries.*`, `group.com.MulcahyHeavyIndustries.CaPowHr`.
   - **AC7:** write `Config/Identity.local.xcconfig` containing
     `DEVELOPMENT_TEAM = ABCDE12345` and `CAPOWHR_BUNDLE_PREFIX = com.example`,
     run `ids` and `git status --porcelain`, then delete the file. Expect
     `ABCDE12345`, `com.example.*`, `group.com.example.CaPowHr`, and the file
     not listed by git.
   - **AC8:** this must print nothing:
     `git grep -nE 'anishp55|MulcahyHeavyIndustries|5PR69DX6MH|UX8Q7W992R' -- '*.swift' '*.plist' '*.entitlements' '*.pbxproj' '*.xcscheme' '*.xcconfig' 'scripts/' ':!Config/Identity.xcconfig' ':!Config/Identity.fork.xcconfig'`
   - **AC9:** `scripts/sim-companion.sh demo`. Copy its
     `[sim-companion]` lines (including `bundle IDs: …`) and its exit code
     into the log. Then undo what it wrote under `docs/diag/`:
     `git restore docs/diag/ios-companion-demo.log docs/diag/ios-companion/`
     and delete any new untracked files it left there.
   - `=== git state ===`: `git status --porcelain`, `git log -1 --format=%H`.
6. Commit `project.pbxproj` and the log
   (`app-identity: project identity from Config/Identity.xcconfig; green run`)
   and push. Never use `--no-verify`.

## Report back
Commit hash, the VERIFY SUMMARY block, every file you changed with its diff,
the AC5–AC9 results in one line each, and anything Xcode did that the steps
didn't ask for (for example a warning on the App Groups capability).
