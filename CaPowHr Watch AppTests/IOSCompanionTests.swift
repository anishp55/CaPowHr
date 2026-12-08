//
//  IOSCompanionTests.swift
//  CaPowHr Watch AppTests
//
//  Acceptance tests for docs/specs/ios-companion.md (pure types only).
//  The `Shared/` types are compiled into the watch app, so they're tested here.
//  AC13–AC18 and AC20–AC32 are wiring, UI, simulator or device checks.
//

import Testing
import Foundation
import HealthKit
@testable import CaPowHr_Watch_App

struct IOSCompanionTests {

    // MARK: - Helpers

    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date {
        t0.addingTimeInterval(seconds)
    }

    /// A snapshot with every field set; `sentAt` is t0 + `sentAt` seconds.
    private func fullSnapshot(sentAt: TimeInterval = 0, watts: Double = 215) -> LiveRideSnapshot {
        LiveRideSnapshot(
            sentAt: at(sentAt),
            workoutType: "indoorCycle",
            distanceUnit: "miles",
            isPaused: false,
            elapsedSeconds: 1930,
            powerWatts: watts,
            heartRateBpm: 142,
            cadenceRpm: 88,
            speedMps: 8.13,
            distanceMeters: 15_626,
            activeKcal: 312,
            hrZone: ZoneReading(index: 2, count: 5),
            powerZone: ZoneReading(index: 3, count: 7),
            powerZoneStatus: .custom
        )
    }

    /// A snapshot with no metric readings (bike not connected yet).
    private func sparseSnapshot() -> LiveRideSnapshot {
        LiveRideSnapshot(
            sentAt: at(0),
            workoutType: "indoorRun",
            distanceUnit: "kilometers",
            isPaused: true,
            elapsedSeconds: 0,
            powerWatts: nil,
            heartRateBpm: nil,
            cadenceRpm: nil,
            speedMps: nil,
            distanceMeters: nil,
            activeKcal: nil,
            hrZone: nil,
            powerZone: nil,
            powerZoneStatus: .ftpPending
        )
    }

    private func jsonObject(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private func context(preferred: Bool = false, ftp: Double?) -> PowerZoneContext {
        PowerZoneContext(hasPreferredPowerZones: preferred, ftpWatts: ftp, computedAt: t0)
    }

    /// Samples every `step` seconds from `from` to `to` (inclusive) at `watts`.
    private func samples(from: TimeInterval, to: TimeInterval, watts: Double, step: TimeInterval = 1) -> [PowerSample] {
        stride(from: from, through: to, by: step).map { PowerSample(date: at($0), watts: watts) }
    }

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "IOSCompanionTests.\(UUID().uuidString)")!
    }

    // MARK: - Live snapshot message (AC1–AC3)

    @Test("AC1: a snapshot survives an encode/decode round-trip unchanged")
    func ac1_roundTrip() {
        let full = fullSnapshot()
        #expect(LiveRideSnapshot.decode(full.encoded()) == full)

        let sparse = sparseSnapshot()
        let decoded = LiveRideSnapshot.decode(sparse.encoded())
        #expect(decoded == sparse)
        #expect(decoded?.powerWatts == nil)
        #expect(decoded?.heartRateBpm == nil)
    }

    @Test("AC1: the JSON carries v = 1 and leaves missing metrics out rather than 0")
    func ac1_jsonShape() {
        #expect(LiveRideSnapshot.currentVersion == 1)
        #expect(fullSnapshot().v == 1)

        let json = jsonObject(sparseSnapshot().encoded())
        #expect(json != nil)
        #expect(json?["v"] as? Int == 1)
        let power = json?["powerWatts"]
        #expect(power == nil || power is NSNull)
    }

    @Test("AC2: malformed data decodes to nil")
    func ac2_malformed() {
        #expect(LiveRideSnapshot.decode(Data()) == nil)
        #expect(LiveRideSnapshot.decode(Data("not json".utf8)) == nil)
        #expect(LiveRideSnapshot.decode(Data(#"{"x":1}"#.utf8)) == nil)
    }

    @Test("AC2: any version other than 1 decodes to nil")
    func ac2_otherVersions() throws {
        for version in [0, 2] {
            var snapshot = fullSnapshot()
            snapshot.v = version
            let data = try JSONEncoder().encode(snapshot)
            #expect(LiveRideSnapshot.decode(data) == nil)
        }
    }

    @Test("AC3: a snapshot with every field set encodes to under 1 KB")
    func ac3_size() {
        let size = fullSnapshot().encoded().count
        #expect(size > 0)
        #expect(size < 1024)
    }

    // MARK: - Phone display state (AC4–AC7)

    @Test("AC4: idle, then waiting when mirroring starts, then live on the first snapshot")
    func ac4_startup() {
        var state = CompanionRideState()
        #expect(state.phase == .idle)

        state.mirroringStarted(at: at(0))
        #expect(state.phase == .waiting)

        let first = fullSnapshot(sentAt: 1)
        state.receive(first, at: at(1))
        #expect(state.phase == .live(first))
    }

    @Test("AC5: more than 3 s without a snapshot goes stale; the next snapshot goes live again")
    func ac5_stale() {
        var state = CompanionRideState()
        state.mirroringStarted(at: at(0))
        let first = fullSnapshot(sentAt: 10)
        state.receive(first, at: at(10))

        state.tick(now: at(13))
        #expect(state.phase == .live(first))

        state.tick(now: at(13.01))
        #expect(state.phase == .stale(first))

        let next = fullSnapshot(sentAt: 20, watts: 230)
        state.receive(next, at: at(20))
        #expect(state.phase == .live(next))
    }

    @Test("AC6: the session ending keeps the last snapshot; the screen stays awake only mid-ride")
    func ac6_endedAndScreen() {
        var state = CompanionRideState()
        #expect(state.keepsScreenAwake == false)

        state.mirroringStarted(at: at(0))
        #expect(state.keepsScreenAwake)

        let last = fullSnapshot(sentAt: 1)
        state.receive(last, at: at(1))
        #expect(state.keepsScreenAwake)

        state.tick(now: at(10))
        #expect(state.phase == .stale(last))
        #expect(state.keepsScreenAwake)

        state.sessionEnded()
        #expect(state.phase == .ended(last))
        #expect(state.keepsScreenAwake == false)
    }

    @Test("AC6: a session that ends before any snapshot is ended with nothing to show")
    func ac6_endedBeforeData() {
        var state = CompanionRideState()
        state.mirroringStarted(at: at(0))
        state.sessionEnded()
        #expect(state.phase == .ended(nil))
        #expect(state.keepsScreenAwake == false)
    }

    @Test("AC7: a snapshot not sent later than the last applied one is ignored")
    func ac7_outOfOrder() {
        var state = CompanionRideState()
        state.mirroringStarted(at: at(0))
        let newer = fullSnapshot(sentAt: 10, watts: 215)
        state.receive(newer, at: at(10))

        state.receive(fullSnapshot(sentAt: 9, watts: 100), at: at(11))
        #expect(state.phase == .live(newer))

        state.receive(fullSnapshot(sentAt: 10, watts: 999), at: at(12))
        #expect(state.phase == .live(newer))

        // Ignored snapshots don't count as fresh data: stale 3 s after the last applied one.
        state.tick(now: at(13.5))
        #expect(state.phase == .stale(newer))
    }

    // MARK: - Phone formatting (AC8)

    @Test("AC8: power, heart rate, cadence and calories as whole numbers with units")
    func ac8_wholeNumbers() {
        #expect(CompanionFormatter.power(123.4) == "123 W")
        #expect(CompanionFormatter.power(122.6) == "123 W")
        #expect(CompanionFormatter.power(0) == "0 W")
        #expect(CompanionFormatter.heartRate(142) == "142 bpm")
        #expect(CompanionFormatter.cadence(85.4) == "85 rpm")
        #expect(CompanionFormatter.calories(311.6) == "312 kcal")
    }

    @Test("AC8: speed and distance follow the snapshot's unit")
    func ac8_units() {
        #expect(CompanionFormatter.speed(8.13, unitRaw: "miles") == "18.2 mph")
        #expect(CompanionFormatter.speed(8.13, unitRaw: "kilometers") == "29.3 km/h")
        #expect(CompanionFormatter.speed(8.13, unitRaw: "furlongs") == "18.2 mph")
        #expect(CompanionFormatter.distance(15_626, unitRaw: "miles") == "9.71 mi")
        #expect(CompanionFormatter.distance(15_626, unitRaw: "kilometers") == "15.63 km")
    }

    @Test("AC8: elapsed time is h:mm:ss, or m:ss under an hour")
    func ac8_elapsed() {
        #expect(CompanionFormatter.elapsed(0) == "0:00")
        #expect(CompanionFormatter.elapsed(59.9) == "0:59")
        #expect(CompanionFormatter.elapsed(125) == "2:05")
        #expect(CompanionFormatter.elapsed(3600) == "1:00:00")
        #expect(CompanionFormatter.elapsed(3725) == "1:02:05")
    }

    @Test("AC8: a missing value is --")
    func ac8_missing() {
        #expect(CompanionFormatter.power(nil) == "--")
        #expect(CompanionFormatter.heartRate(nil) == "--")
        #expect(CompanionFormatter.cadence(nil) == "--")
        #expect(CompanionFormatter.speed(nil, unitRaw: "miles") == "--")
        #expect(CompanionFormatter.distance(nil, unitRaw: "kilometers") == "--")
        #expect(CompanionFormatter.calories(nil) == "--")
        #expect(CompanionFormatter.zone(nil) == "--")
    }

    @Test("AC8: zones are Zn; power zone shows FTP pending when there is no FTP")
    func ac8_zones() {
        let z3 = ZoneReading(index: 3, count: 7)
        #expect(CompanionFormatter.zone(ZoneReading(index: 2, count: 5)) == "Z2")
        #expect(CompanionFormatter.powerZone(z3, status: .custom) == "Z3")
        #expect(CompanionFormatter.powerZone(z3, status: .system) == "Z3")
        #expect(CompanionFormatter.powerZone(nil, status: .ftpPending) == "FTP pending")
        #expect(CompanionFormatter.powerZone(z3, status: .ftpPending) == "FTP pending")
        #expect(CompanionFormatter.powerZone(nil, status: .custom) == "--")
        #expect(CompanionFormatter.powerZone(nil, status: .unavailable) == "--")
    }

    // MARK: - Power zones (AC9–AC12)

    @Test("AC9: below watchOS 27 zones are unavailable, whatever the context")
    func ac9_unavailable() {
        #expect(PowerZonePlan.status(context: context(preferred: true, ftp: 200), zonesAvailable: false) == .unavailable)
        #expect(PowerZonePlan.status(context: nil, zonesAvailable: false) == .unavailable)
    }

    @Test("AC9: Health's preferred power zones win over an FTP")
    func ac9_system() {
        #expect(PowerZonePlan.status(context: context(preferred: true, ftp: 200), zonesAvailable: true) == .system)
        #expect(PowerZonePlan.status(context: context(preferred: true, ftp: nil), zonesAvailable: true) == .system)
    }

    @Test("AC9: an FTP of at least 50 W gives custom zones")
    func ac9_custom() {
        #expect(PowerZonePlan.status(context: context(ftp: 200), zonesAvailable: true) == .custom(ftpWatts: 200))
        #expect(PowerZonePlan.status(context: context(ftp: 50), zonesAvailable: true) == .custom(ftpWatts: 50))
    }

    @Test("AC9: no context, no FTP, or an FTP under 50 W is FTP pending")
    func ac9_pending() {
        #expect(PowerZonePlan.status(context: nil, zonesAvailable: true) == .ftpPending)
        #expect(PowerZonePlan.status(context: context(ftp: nil), zonesAvailable: true) == .ftpPending)
        #expect(PowerZonePlan.status(context: context(ftp: 49.9), zonesAvailable: true) == .ftpPending)
    }

    @Test("AC10: boundaries are 55/75/90/105/120/150 % of FTP in whole watts")
    func ac10_values() {
        #expect(PowerZonePlan.boundaries(ftpWatts: 200) == [110, 150, 180, 210, 240, 300])
        #expect(PowerZonePlan.boundaries(ftpWatts: 237) == [130, 178, 213, 249, 284, 356])
    }

    @Test("AC10: 7 zones, strictly ascending, within HealthKit's 3–9 limit")
    func ac10_shape() {
        for ftp in [50.0, 100, 200, 400] {
            let bounds = PowerZonePlan.boundaries(ftpWatts: ftp)
            #expect(bounds.count == 6)
            #expect((3...9).contains(bounds.count + 1))
            #expect(zip(bounds, bounds.dropFirst()).allSatisfy { $0 < $1 })
        }
    }

    @Test("AC11: constant 200 W for 25 min (or exactly 20 min) is best 200 W")
    func ac11_constant() {
        let best25 = BestTwentyMinutePower.best(samples: samples(from: 0, to: 1500, watts: 200))
        #expect(abs((best25 ?? 0) - 200) < 0.01)
        let best20 = BestTwentyMinutePower.best(samples: samples(from: 0, to: 1200, watts: 200))
        #expect(abs((best20 ?? 0) - 200) < 0.01)
    }

    @Test("AC11: less than 20 minutes of samples, or none, gives nil")
    func ac11_tooShort() {
        #expect(BestTwentyMinutePower.best(samples: samples(from: 0, to: 1140, watts: 200)) == nil)
        #expect(BestTwentyMinutePower.best(samples: []) == nil)
    }

    @Test("AC11: a 60 s dropout counts as 0 W (25 min at 200 W → 190 W)")
    func ac11_dropout() {
        let input = samples(from: 0, to: 700, watts: 200) + samples(from: 760, to: 1500, watts: 200)
        let best = BestTwentyMinutePower.best(samples: input)
        #expect(abs((best ?? 0) - 190) < 0.01)
    }

    @Test("AC11: a gap of exactly 5 s still holds the watts")
    func ac11_fiveSecondGap() {
        let best = BestTwentyMinutePower.best(samples: samples(from: 0, to: 1500, watts: 200, step: 5))
        #expect(abs((best ?? 0) - 200) < 0.01)
    }

    @Test("AC11: the best window is found inside a longer ride, whatever the input order")
    func ac11_slidingWindow() {
        let ride = samples(from: 0, to: 600, watts: 100)
            + samples(from: 601, to: 1800, watts: 300)
            + samples(from: 1801, to: 2400, watts: 100)
        let best = BestTwentyMinutePower.best(samples: Array(ride.reversed()))
        #expect(abs((best ?? 0) - 300) < 0.01)
    }

    @Test("AC11: FTP is 95% of the best 20-minute power")
    func ac11_ftp() {
        #expect(abs(BestTwentyMinutePower.ftp(fromBest: 200) - 190) < 0.001)
    }

    @Test("AC12: a power-zone context survives an encode/decode round-trip unchanged")
    func ac12_roundTrip() {
        for original in [context(preferred: false, ftp: 212.5), context(preferred: true, ftp: nil)] {
            #expect(PowerZoneContext.decode(original.encoded()) == original)
        }
        #expect(context(ftp: 200).v == 1)
    }

    @Test("AC12: malformed data or another version decodes to nil")
    func ac12_badData() throws {
        #expect(PowerZoneContext.decode(Data("nope".utf8)) == nil)
        var other = context(ftp: 200)
        other.v = 2
        #expect(PowerZoneContext.decode(try JSONEncoder().encode(other)) == nil)
    }

    @Test("AC12: the watch stores the context as JSON under powerZoneContext and reads it back")
    func ac12_storage() {
        let store = defaults()
        #expect(AppSettings.powerZoneContextKey == "powerZoneContext")

        let saved = context(ftp: 212.5)
        AppSettings.setPowerZoneContext(saved, in: store)
        #expect(store.data(forKey: "powerZoneContext") != nil)
        #expect(AppSettings.powerZoneContext(in: store) == saved)

        AppSettings.setPowerZoneContext(nil, in: store)
        #expect(store.object(forKey: "powerZoneContext") == nil)
        #expect(AppSettings.powerZoneContext(in: store) == nil)
    }

    @Test("AC12: an absent or unreadable stored context reads as nil")
    func ac12_absentOrUnreadable() {
        let store = defaults()
        #expect(AppSettings.powerZoneContext(in: store) == nil)
        store.set(Data("garbage".utf8), forKey: "powerZoneContext")
        #expect(AppSettings.powerZoneContext(in: store) == nil)
    }

    // MARK: - Start from the phone (AC19)

    private func configuration(_ activity: HKWorkoutActivityType, _ location: HKWorkoutSessionLocationType) -> HKWorkoutConfiguration {
        let config = HKWorkoutConfiguration()
        config.activityType = activity
        config.locationType = location
        return config
    }

    @Test("AC19: indoor cycling, running, walking and rowing map to the four workout types")
    func ac19_indoorTypes() {
        #expect(WorkoutType(workoutConfiguration: configuration(.cycling, .indoor)) == .indoorCycle)
        #expect(WorkoutType(workoutConfiguration: configuration(.running, .indoor)) == .indoorRun)
        #expect(WorkoutType(workoutConfiguration: configuration(.walking, .indoor)) == .indoorWalk)
        #expect(WorkoutType(workoutConfiguration: configuration(.rowing, .indoor)) == .indoorRow)
    }

    @Test("AC19: anything else, including outdoor, maps to nil")
    func ac19_others() {
        #expect(WorkoutType(workoutConfiguration: configuration(.cycling, .outdoor)) == nil)
        #expect(WorkoutType(workoutConfiguration: configuration(.cycling, .unknown)) == nil)
        #expect(WorkoutType(workoutConfiguration: configuration(.yoga, .indoor)) == nil)
    }
}
