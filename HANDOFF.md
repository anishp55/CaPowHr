# HANDOFF — slice `app-identity` (from `main`): project wiring + verify (Codex)

Read `AGENTS.md`, `CLAUDE.md` and `CLAUDE.fork.md` on `dev` first. This
handoff lives on `dev`; the work is on branch **`app-identity`**, cut from
`main`, which goes to our `main` and then upstream. Spec on that branch:
`docs/specs/app-identity.md`. Results go in
**`docs/diag/slice-app-identity-verify.log` on `dev`**, never on
`app-identity` (no logs, handoffs or fork files on branches for `main`).

## Context
`app-identity` already has the code, tests and docs (`a29d807`); the same
change was verified on `dev` (PR #2). `main` has five targets (no iOS UI
tests, no companion keys) and upstream's identity. This run also answers one
open question: does `main` build in the simulator with upstream's team
(`UX8Q7W992R`), which isn't in this Mac's accounts?

**Allowed scope on `app-identity`:** `CaPowHr.xcodeproj/project.pbxproj`, in
Xcode, not by hand. Don't touch the Signing & Capabilities tab. Change no
other tracked file.

## Steps
1. `git fetch origin`, `git switch app-identity` (tracking
   `origin/app-identity`). `git status` clean. Note HEAD.
2. **In Xcode:**
   a. Add `Config/Identity.xcconfig` next to `Secrets.xcconfig` (no target
      membership).
   b. Project `CaPowHr` → Info → Configurations: base the **project** row of
      Debug and Release on `Identity`. Leave the targets' bases as they are.
   c. Delete the target-level `DEVELOPMENT_TEAM` (Debug and Release) from
      `CaPowHr`, `CaPowHr Watch App` and `CaPowHrComplicationsExtension`
      (the two test targets have none).
   d. `PRODUCT_BUNDLE_IDENTIFIER` (Debug and Release):

      | Target | Value |
      |---|---|
      | CaPowHr | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr` |
      | CaPowHr Watch App | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr.watchkitapp` |
      | CaPowHrComplicationsExtension | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr.watchkitapp.complications` |
      | CaPowHr Watch AppTests | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr-Watch-AppTests` |
      | CaPowHr Watch AppUITests | `$(CAPOWHR_BUNDLE_PREFIX).CaPowHr-Watch-AppUITests` |

3. `git diff CaPowHr.xcodeproj/project.pbxproj`: only the file reference and
   group entry, 2 `baseConfigurationReference` lines, 6 removed
   `DEVELOPMENT_TEAM` lines, 10 `PRODUCT_BUNDLE_IDENTIFIER` lines.
4. **Upstream identity (no local file):** make sure
   `Config/Identity.local.xcconfig` doesn't exist. Run
   `VERIFY_DEST=id=<primary watch UDID from dev's scripts/sim-pair.env> VERIFY_UI=1 scripts/verify.sh`.
   Expect RESULT: PASS with every test passing, including the 4
   `AppIdentityTests`. If the build fails on signing, stop and log the first
   errors; don't work around them.
5. Record `ids` (below) and the processed entitlements
   (`find build/DerivedData-verify -name '*-Simulated.xcent' | grep -E 'CaPowHr Watch App|Complications'`,
   `plutil -p` each). Expect `UX8Q7W992R`, `com.MulcahyHeavyIndustries.*`,
   `group.com.MulcahyHeavyIndustries.CaPowHr`.
6. **Owner's identity (local file):** create `Config/Identity.local.xcconfig`
   with exactly:
   ```
   DEVELOPMENT_TEAM = 5PR69DX6MH
   CAPOWHR_BUNDLE_PREFIX = com.anishp55
   ```
   **Keep this file** (gitignored; the owner builds `main`-based branches as
   their own app with it). Run the same verify, then `ids` and the
   entitlements again. Expect `5PR69DX6MH`, `com.anishp55.*`,
   `group.com.anishp55.CaPowHr`, and `git status --porcelain` showing only
   the pbxproj.
7. AC7: this must print nothing:
   `git grep -nE 'MulcahyHeavyIndustries|UX8Q7W992R' -- '*.swift' '*.plist' '*.entitlements' '*.pbxproj' ':!Config/Identity.xcconfig'`
8. Commit only `project.pbxproj` on `app-identity`
   (`App identity: project based on Config/Identity.xcconfig`) and push.
9. `git switch dev`, `git pull`. Write
   `docs/diag/slice-app-identity-verify.log`: the `app-identity` commit you
   pushed, both VERIFY SUMMARY blocks (step 4, step 6), the pbxproj diff, the
   step 5/6/7 outputs under headers. Commit only that log on `dev`
   (`slice app-identity: verify log`) and push.

`ids`:
```
ids() { for c in Debug Release; do for t in "CaPowHr" "CaPowHr Watch App" "CaPowHrComplicationsExtension" "CaPowHr Watch AppTests" "CaPowHr Watch AppUITests"; do echo "== $t ($c)"; xcodebuild -project CaPowHr.xcodeproj -target "$t" -configuration "$c" -showBuildSettings 2>/dev/null | grep -E '^ +(DEVELOPMENT_TEAM|PRODUCT_BUNDLE_IDENTIFIER|CAPOWHR_APP_GROUP) = '; done; done; }
```

## Report back
Both commit hashes, both VERIFY SUMMARY blocks, the step 5–7 results in one
line each, every file you changed with its diff, and anything Xcode did that
this didn't ask for.
