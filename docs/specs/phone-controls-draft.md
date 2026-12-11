# DRAFT — ios-companion: phone controls and pairing (AC37–AC48)

**Status:** draft for review (moved into the repo from the claude.ai project doc on 2026-12-10). Goes into a new spec,
`docs/specs/phone-controls.md`, on `feature/phone-controls`, branched from
`dev` (the fork's working branch since 2026-12-10). Numbering may restart there.
Decisions so far (owner, 2026-12-09): the phone gets Pause, Resume and End;
with "Ask Every Time", Save/Discard shows on **both** phone and watch, first
answer wins; pairing happens **during a phone-started ride**, picking from
the watch's scan list.

## Design in one paragraph
The watch stays the only thing that controls the workout and the bike. The
phone sends **commands** (pause, resume, end, save, discard, connect to this
device), and the watch runs them through the same code as its own buttons,
so the timer, calories, Health save and trusted devices behave the same
whichever device you tap. The watch sends **events** back (the scan list,
"waiting for Save/Discard", saved, discarded, connected, connection
failed). During the ride, messages use the mirrored session's data channel.
Once the ride has ended that channel may be gone, so the Save/Discard
exchange uses WatchConnectivity messages. Both apps are open at that point,
so they can reach each other. In the simulator, everything goes over
WatchConnectivity (AC33 extended).

## Acceptance criteria

**Messages** (pure, `Shared/CompanionMessage.swift`; tests in
`CaPowHr Watch AppTests/IOSCompanionControlsTests.swift`)

37. AC37: `PhoneCommand` (pause, resume, end, save, discard,
    connect(deviceID)) and `WatchEvent` (scanResults([DeviceListing]),
    awaitingSave, saved, discarded, connected(name), connectFailed(name))
    survive an encode/decode round-trip, carry `v` = 1, and decode to nil
    for malformed data or any other version. A `DeviceListing` has id,
    name, signal (RSSI) and kind (bike, treadmill, rower, power, cadence,
    heart rate, other).
38. AC38: The messages can't be confused with `LiveRideSnapshot`. A
    snapshot doesn't decode as a command or event, and the other way round.
    This keeps the existing 1 Hz channel working unchanged.

**Pause, Resume, End** (watch: `WorkoutManager`; phone: ride screen)

39. AC39: The phone's ride screen shows **Pause** (or **Resume** while
    paused) and **End** while the ride is live or stale. They're hidden on
    the start screen, while waiting, and after the ride ends.
40. AC40: The watch runs a phone **pause** or **resume** exactly like its
    own buttons: the timer stops and starts, calories hold and
    re-baseline, and the next snapshot shows the new state. A command that
    doesn't change anything (pause while paused, anything with no ride
    running) is ignored and logged.
41. AC41: **End** asks "End workout?" on the phone first. Confirming sends
    **end**, which the watch runs exactly like its own Stop.
42. AC42: Save/Discard follows the watch's **After Workout** setting.
    Auto-save saves, and both screens show the ride as ended. **Ask Every
    Time** shows Save/Discard on the watch (as today) **and** on the phone.
    The first answer wins, from either device. The other prompt closes,
    and the result shows on both ("Saved" / "Discarded").
43. AC43: `SaveDecision` (pure) implements "first answer wins": from
    *waiting*, the first save or discard, from either device, is applied
    and reported. Every later answer is ignored. An answer that arrives
    while nothing is waiting is ignored.
44. AC44: Ending, pausing or resuming on the **watch** still works and
    shows on the phone. If the phone's "End workout?" or Save/Discard
    prompt is open when the watch decides, the phone's prompt closes.

**Pairing during a phone-started ride**

45. AC45: When a ride starts from the phone and the watch has no connected
    bike, the phone shows **"Pick your bike"**: the watch's scan list
    (name, kind, signal), strongest first, refreshed about every second,
    at most 10 entries. The list disappears once the watch connects to any
    device, including its own reconnect to a trusted bike.
46. AC46: Tapping an entry sends **connect(deviceID)**. The watch connects
    to it the same way as picking it on the watch, which also makes it
    trusted. The phone shows "Connecting…", then the normal ride screen
    on **connected**, or "Couldn't connect to <name>" with the list again
    on **connectFailed**.
47. AC47: `PairingState` (pure, on the phone): idle → choosing(list) →
    connecting(device) → connected, or back to choosing on failure. A new
    scan list while connecting doesn't drop the "Connecting…" state.
    Events for a different device than the one being connected are
    ignored.

**Re-pairing bug** (found by the owner)

48. AC48: After the app has sat in the background (for example
    overnight) and you connect to the bike again, on the watch or (once
    AC45 exists) from the phone, the watch's **Start** button appears
    without force-quitting the app. **Root cause first:** reproduce it
    with a device Bluetooth log before any fix (CLAUDE.md lesson). The
    test is written once the cause is known.

    Owner's report (2026-12-09):
    - It has happened since the App Store build, so it predates the
      companion (and is probably upstream too).
    - Steps: ride and save the workout. The next day, Grupetto shows
      nothing connected. Open CaPowHr on the watch (it was still running
      in the background), tap Connect Sensors and pick Grupetto. Grupetto
      shows connected, but the Start button never enables. Force-quitting
      the app and connecting again works.
    - Not known yet: whether the watch disconnected after the ride, and
      what the top icon row shows when it's stuck (green bike = the watch
      thinks a bike is connected; four orange icons = it thinks nothing
      is connected).
    - The Start button only enables when `WorkoutManager.connectedDevices`
      isn't empty, so the bike connects but that list never gets the
      entry. Why is the question for the log.
    - Evidence wanted: a BLE log captured on the watch while it's stuck,
      before force-quitting, plus the icon row.

**Carried from the ios-companion review (2026-12-10)** (candidate ACs; to word
and number in the spec)

- Power zone colour and label on the phone come from the displayed watts and
  the zone boundaries the phone already computed, not from HealthKit's last
  zone update, which trails the watts (owner saw 90 W as Z3 and Z5 at FTP
  ≈ 91 W). HealthKit's zones stay what's saved with the workout. Capture a
  Debug ride log of zone updates against watts first, to measure the lag.
- Mirroring recovers after HealthKit reports the link disconnected
  (`didDisconnectFromRemoteDeviceWithError` sets `isMirroring = false` and
  nothing restarts it, so the phone stays stale for the rest of the ride).
- Device checks not done for ios-companion: the phone's lag (timed), and the
  phone backgrounded or locked mid-ride.

**Simulator** (DEBUG + simulator only, like AC33)

- AC33 extended: commands and events also go over WatchConnectivity in
  simulator builds.
- `-fakeScanDevice 1` on the watch adds a "Simulator Bike" to the scan list.
  Connecting to it starts the virtual bike (150 W) and counts as a
  connected bike. `sim-companion.sh` gets a `controls` scenario (phone
  start → pick Simulator Bike → pause → resume → end → Save on the phone)
  and the iOS UI tests cover the buttons, the confirmation, Save/Discard
  and the pick list.

## Out of scope
- Pairing without starting a ride (option A, off-label launch).
- Forgetting or listing trusted devices from the phone (phone-settings).
- Laps from the phone.

## What only the owner's devices can prove
Commands over the real mirrored session, the real Bluetooth scan and
connect with the Bike+ via Grupetto, the watch's own Save/Discard closing
when the phone answers, the re-pairing bug's cause, and the mirroring
recovery after a real disconnect.
