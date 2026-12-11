#!/usr/bin/env bash
# sim-companion.sh <demo|ride|phone-start> — iPhone companion simulator runs
# (docs/specs/ios-companion.md, AC32). DEBUG builds only. Never erases a
# simulator.
#
#   demo         iPhone only: -companionDemo 1 (canned 60 s ride).
#   ride         Watch scripted ride (150 W, 180 s) mirrored to the iPhone;
#                the iPhone sends a zone context with FTP 200 first.
#   phone-start  The iPhone starts the ride (-autoStartWatch indoorCycle);
#                the watch's virtual bike pedals and its scripted stop ends it.
#
# Output (committed by Codex):
#   docs/diag/ios-companion-<scenario>.log        both devices' capowhr logs
#   docs/diag/ios-companion/<scenario>-<device>-<t>.png   screenshots
#
# Env:
#   SIM_PHONE / SIM_WATCH   simulator UDIDs (default: the primary pair in
#                           scripts/sim-pair.env)
#   SIM_TIMEOUT             seconds before giving up (default 360)

set -uo pipefail

SCENARIO="${1:-}"
case "$SCENARIO" in
    demo|ride|phone-start) ;;
    *) echo "usage: scripts/sim-companion.sh <demo|ride|phone-start>" >&2; exit 64 ;;
esac

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
PROJECT="CaPowHr.xcodeproj"
DERIVED="$ROOT/build/DerivedData-sim"
OUT="$ROOT/docs/diag"
SHOTS="$OUT/ios-companion"
LOG="$OUT/ios-companion-$SCENARIO.log"
TIMEOUT="${SIM_TIMEOUT:-360}"
mkdir -p "$SHOTS"
: > "$LOG"

say() { echo "[sim-companion] $*" | tee -a "$LOG"; }

# --- The primary iPhone + watch pair, by UDID --------------------------------
# shellcheck source=sim-pair.env
source "$ROOT/scripts/sim-pair.env"
PHONE="${SIM_PHONE:-$SIM_PRIMARY_PHONE}"
WATCH="${SIM_WATCH:-$SIM_PRIMARY_WATCH}"
if [[ -z "$PHONE" || -z "$WATCH" ]]; then
    echo "ERROR: primary pair not set up; fill in scripts/sim-pair.env or set SIM_PHONE/SIM_WATCH" >&2
    exit 2
fi

pair_state() {  # prints the pair's state, e.g. "(active, connected)", or nothing
    xcrun simctl list pairs -j | jq -r --arg w "$WATCH" --arg p "$PHONE" '
        .pairs | to_entries
        | map(select(.value.watch.udid == $w and .value.phone.udid == $p))
        | first.value.state // empty'
}

if [[ -z "$(pair_state)" ]]; then
    say "pairing watch $WATCH with phone $PHONE"
    xcrun simctl pair "$WATCH" "$PHONE" >>"$LOG" 2>&1 || { echo "ERROR: pairing failed" >&2; exit 2; }
fi
say "scenario=$SCENARIO phone=$PHONE watch=$WATCH commit=$(git rev-parse --short HEAD)"

for dev in "$PHONE" "$WATCH"; do
    xcrun simctl boot "$dev" >/dev/null 2>&1 || true
done
xcrun simctl bootstatus "$PHONE" -b >/dev/null 2>&1 || true

# Mirroring, startWatchApp and WatchConnectivity need an active, connected pair.
STATE=""
for _ in $(seq 1 30); do
    STATE="$(pair_state)"
    [[ "$STATE" == *"active, connected"* ]] && break
    sleep 2
done
say "pair state: ${STATE:-not paired}"
if [[ "$STATE" != *"active, connected"* ]]; then
    say "ERROR: the pair isn't active and connected; fix it in Xcode (Devices and Simulators) and rerun"
    exit 2
fi

# --- Build and install (iOS scheme embeds the watch app) --------------------
say "building CaPowHr (Debug) for the iPhone simulator"
if ! xcodebuild -project "$PROJECT" -scheme CaPowHr -configuration Debug \
        -destination "id=$PHONE" -derivedDataPath "$DERIVED" build >>"$LOG.build" 2>&1; then
    say "BUILD FAILED; see the end of $LOG.build"
    tail -40 "$LOG.build" >>"$LOG"
    exit 1
fi
PHONE_APP="$DERIVED/Build/Products/Debug-iphonesimulator/CaPowHr.app"
WATCH_APP="$DERIVED/Build/Products/Debug-watchsimulator/CaPowHr Watch App.app"
# Bundle IDs come from the build (Config/Identity.xcconfig; app-identity spec).
PHONE_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PHONE_APP/Info.plist")"
WATCH_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$WATCH_APP/Info.plist")"
if [[ -z "$PHONE_BUNDLE" || -z "$WATCH_BUNDLE" ]]; then
    say "could not read bundle IDs from the built apps"
    exit 1
fi
say "bundle IDs: $PHONE_BUNDLE, $WATCH_BUNDLE"
xcrun simctl install "$PHONE" "$PHONE_APP" >>"$LOG" 2>&1 || { say "phone install failed"; exit 1; }
xcrun simctl install "$WATCH" "$WATCH_APP" >>"$LOG" 2>&1 || { say "watch install failed"; exit 1; }

# --- Health permissions -----------------------------------------------------
if xcrun simctl help privacy 2>&1 | grep -qw health; then
    xcrun simctl privacy "$PHONE" grant health "$PHONE_BUNDLE" >>"$LOG" 2>&1 || true
    xcrun simctl privacy "$WATCH" grant health "$WATCH_BUNDLE" >>"$LOG" 2>&1 || true
    say "health access granted with simctl privacy"
else
    say "simctl privacy can't grant Health: Allow Health on both simulators if asked"
    if [[ -t 0 ]]; then
        read -r -p "Allow Health on the iPhone and watch simulators (open each app once), then press Return: "
    fi
fi

# --- Logs and screenshots ---------------------------------------------------
PIDS=()
cleanup() {
    for pid in "${PIDS[@]:-}"; do [[ -n "$pid" ]] && kill "$pid" 2>/dev/null; done
}
trap cleanup EXIT

stream() {  # stream <udid> <label>
    xcrun simctl spawn "$1" log stream --style compact --level debug \
        --predicate 'subsystem == "capowhr"' 2>&1 | sed -l "s/^/[$2] /" >>"$LOG" &
    PIDS+=($!)
}
stream "$PHONE" phone
stream "$WATCH" watch
sleep 2

T0=$SECONDS
shot() {
    local t=$((SECONDS - T0))
    xcrun simctl io "$PHONE" screenshot "$SHOTS/$SCENARIO-phone-$t.png" >/dev/null 2>&1
    if [[ "$SCENARIO" != "demo" ]]; then
        xcrun simctl io "$WATCH" screenshot "$SHOTS/$SCENARIO-watch-$t.png" >/dev/null 2>&1
    fi
}

# --- Launch the scenario ----------------------------------------------------
xcrun simctl terminate "$PHONE" "$PHONE_BUNDLE" >/dev/null 2>&1 || true
xcrun simctl terminate "$WATCH" "$WATCH_BUNDLE" >/dev/null 2>&1 || true
case "$SCENARIO" in
    demo)
        xcrun simctl launch "$PHONE" "$PHONE_BUNDLE" -companionDemo 1 >>"$LOG" 2>&1
        DONE_PATTERN="companion demo feed ended"
        ;;
    ride)
        xcrun simctl launch "$PHONE" "$PHONE_BUNDLE" -zoneContextFTP 200 >>"$LOG" 2>&1
        sleep 10   # let the zone context reach the watch
        # The context wakes the watch app in the background, and launching a
        # running app ignores new arguments, so close it first.
        xcrun simctl terminate "$WATCH" "$WATCH_BUNDLE" >/dev/null 2>&1 || true
        sleep 2
        xcrun simctl launch "$WATCH" "$WATCH_BUNDLE" \
            -virtualBikeWatts 150 -autoRideSeconds 180 >>"$LOG" 2>&1
        DONE_PATTERN="finishWorkout"
        ;;
    phone-start)
        # The watch app runs first with a virtual bike and a scripted stop;
        # its scripted start waits 20 s, after the phone has started the ride.
        xcrun simctl launch "$WATCH" "$WATCH_BUNDLE" \
            -virtualBikeWatts 150 -autoRideSeconds 180 -autoStartDelaySeconds 20 >>"$LOG" 2>&1
        sleep 3
        xcrun simctl launch "$PHONE" "$PHONE_BUNDLE" \
            -zoneContextFTP 200 -autoStartWatch indoorCycle >>"$LOG" 2>&1
        DONE_PATTERN="finishWorkout"
        ;;
esac

# --- Wait for the end, with screenshots every 30 s --------------------------
RESULT="TIMEOUT"
NEXT_SHOT=5
while (( SECONDS - T0 < TIMEOUT )); do
    if (( SECONDS - T0 >= NEXT_SHOT )); then
        shot
        NEXT_SHOT=$((NEXT_SHOT + 30))
    fi
    if grep -q "$DONE_PATTERN" "$LOG"; then
        RESULT="DONE"
        break
    fi
    sleep 1
done
sleep 3
shot

{
    echo ""
    echo "=== SIM-COMPANION SUMMARY ==="
    echo "scenario: $SCENARIO  result: $RESULT  seconds: $((SECONDS - T0))"
    echo "watch: mirroring started=$(grep -c '\[watch\].*mirroring started' "$LOG")" \
         "sent=$(grep -c '\[watch\].*sent snapshot' "$LOG")" \
         "send failed=$(grep -c '\[watch\].*send failed' "$LOG")"
    echo "phone: mirrored session=$(grep -c '\[phone\].*mirrored session received' "$LOG")" \
         "received=$(grep -c '\[phone\].*received snapshots' "$LOG")"
    echo "debug transport (AC33): watch sent=$(grep -c '\[watch\].*debug transport sent snapshot' "$LOG")" \
         "ended=$(grep -c '\[watch\].*debug transport sent ended' "$LOG")" \
         "unreachable=$(grep -c '\[watch\].*debug transport: phone not reachable' "$LOG")" \
         "phone received=$(grep -c '\[phone\].*debug transport received' "$LOG")" \
         "phone ride ended=$(grep -c '\[phone\].*ride ended' "$LOG")"
    echo "zones: $(grep -E 'power zone status|custom power zones|zone context (stored|sent)' "$LOG" | sed -E 's/.*\] //' | sort -u | tr '\n' ';')"
    echo "screenshots: $(ls "$SHOTS" | grep -c "^$SCENARIO-")"
} | tee -a "$LOG"
rm -f "$LOG.build"
[[ "$RESULT" == "DONE" ]]
