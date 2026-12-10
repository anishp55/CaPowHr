//
//  IOSCompanionChartTests.swift
//  CaPowHr Watch AppTests
//
//  Acceptance tests for docs/specs/ios-companion.md AC34–AC35 (zone colours
//  and chart history). AC36 (the graphs on screen) is checked in the
//  simulator screenshots and the iOS UI tests.
//

import Testing
import Foundation
@testable import CaPowHr_Watch_App

struct IOSCompanionChartTests {

    // MARK: - Helpers

    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func snapshot(
        elapsed: Double,
        watts: Double? = 200,
        bpm: Double? = 140,
        powerZone: ZoneReading? = ZoneReading(index: 3, count: 7),
        hrZone: ZoneReading? = ZoneReading(index: 2, count: 5),
        paused: Bool = false,
        sentAt: Double? = nil
    ) -> LiveRideSnapshot {
        LiveRideSnapshot(
            sentAt: t0.addingTimeInterval(sentAt ?? elapsed),
            workoutType: "indoorCycle",
            distanceUnit: "miles",
            isPaused: paused,
            elapsedSeconds: elapsed,
            powerWatts: watts,
            heartRateBpm: bpm,
            cadenceRpm: 85,
            speedMps: 8,
            distanceMeters: elapsed * 8,
            activeKcal: elapsed * 0.2,
            hrZone: hrZone,
            powerZone: powerZone,
            powerZoneStatus: .custom
        )
    }

    private func points(_ elapsed: [Double]) -> [ChartPoint] {
        elapsed.map { ChartPoint(elapsed: $0, value: 100, zone: nil) }
    }

    // MARK: - Zone colours (AC34)

    @Test("AC34: heart-rate zones 1–5 are blue, cyan, lime, orange, pink (Apple Fitness)")
    func ac34_heartRateScale() {
        let colours = (1...5).map { ZonePalette.heartRateColor(ZoneReading(index: $0, count: 5)) }
        #expect(colours == [.blue, .cyan, .lime, .orange, .pink])
    }

    @Test("AC34: power zones 1–7 are gray, blue, green, yellow, orange, red, purple")
    func ac34_powerScale() {
        let colours = (1...7).map { ZonePalette.powerColor(ZoneReading(index: $0, count: 7)) }
        #expect(colours == [.gray, .blue, .green, .yellow, .orange, .red, .purple])
    }

    @Test("AC34: the same zone number gets each scale's own colour")
    func ac34_separateScales() {
        let z2hr = ZoneReading(index: 2, count: 5)
        let z2power = ZoneReading(index: 2, count: 7)
        #expect(ZonePalette.heartRateColor(z2hr) == .cyan)
        #expect(ZonePalette.powerColor(z2power) == .blue)
    }

    @Test("AC34: no zone is gray")
    func ac34_noZone() {
        #expect(ZonePalette.heartRateColor(nil) == .gray)
        #expect(ZonePalette.powerColor(nil) == .gray)
    }

    @Test("AC34: an index outside the scale clamps to its nearest end")
    func ac34_clamps() {
        #expect(ZonePalette.heartRateColor(ZoneReading(index: 0, count: 5)) == .blue)
        #expect(ZonePalette.heartRateColor(ZoneReading(index: 6, count: 6)) == .pink)
        #expect(ZonePalette.powerColor(ZoneReading(index: 9, count: 9)) == .purple)
    }

    // MARK: - Chart history (AC35)

    @Test("AC35: each snapshot adds a power point and an HR point with their zones")
    func ac35_appends() {
        var history = RideHistory()
        for second in 1...3 {
            history.append(snapshot(elapsed: Double(second), watts: Double(200 + second)))
        }
        #expect(history.power.map(\.elapsed) == [1, 2, 3])
        #expect(history.power.map(\.value) == [201, 202, 203])
        #expect(history.power.last?.zone == ZoneReading(index: 3, count: 7))
        #expect(history.heartRate.map(\.value) == [140, 140, 140])
        #expect(history.heartRate.last?.zone == ZoneReading(index: 2, count: 5))
    }

    @Test("AC35: a missing value adds no point to that series")
    func ac35_missingValues() {
        var history = RideHistory()
        history.append(snapshot(elapsed: 1, watts: nil, bpm: 130))
        history.append(snapshot(elapsed: 2, watts: 210, bpm: nil))
        #expect(history.power.map(\.elapsed) == [2])
        #expect(history.heartRate.map(\.elapsed) == [1])
    }

    @Test("AC35: paused snapshots and a repeated elapsed time add nothing")
    func ac35_pausedAndRepeats() {
        var history = RideHistory()
        history.append(snapshot(elapsed: 10))
        history.append(snapshot(elapsed: 11, paused: true))
        history.append(snapshot(elapsed: 10, watts: 999))
        #expect(history.power.map(\.elapsed) == [10])
        #expect(history.power.map(\.value) == [200])
    }

    @Test("AC35: an elapsed time lower than the last one starts a new ride")
    func ac35_newRide() {
        var history = RideHistory()
        history.append(snapshot(elapsed: 100))
        history.append(snapshot(elapsed: 101))
        history.append(snapshot(elapsed: 5))
        #expect(history.power.map(\.elapsed) == [5])
        #expect(history.heartRate.map(\.elapsed) == [5])
    }

    @Test("AC35: only the last 10 minutes are kept")
    func ac35_window() {
        var history = RideHistory()
        for second in 0...700 {
            history.append(snapshot(elapsed: Double(second)))
        }
        #expect(history.power.first?.elapsed == 100)
        #expect(history.power.last?.elapsed == 700)
        #expect(history.power.count == 601)
        #expect(history.heartRate.count == 601)
    }

    @Test("AC35: a gap of more than 5 s splits the line; exactly 5 s doesn't")
    func ac35_segments() {
        #expect(RideHistory.segments(points([1, 2, 3, 10, 11])).map { $0.map(\.elapsed) } == [[1, 2, 3], [10, 11]])
        #expect(RideHistory.segments(points([1, 6, 11])).map { $0.map(\.elapsed) } == [[1, 6, 11]])
        #expect(RideHistory.segments(points([42])).map { $0.map(\.elapsed) } == [[42]])
        #expect(RideHistory.segments([]).isEmpty)
    }

    @Test("AC35: the ride state records history only for snapshots it applies, and clears it on a new session")
    func ac35_rideState() {
        var state = CompanionRideState()
        state.mirroringStarted(at: t0)
        state.receive(snapshot(elapsed: 1, sentAt: 1), at: t0.addingTimeInterval(1))
        state.receive(snapshot(elapsed: 2, sentAt: 2), at: t0.addingTimeInterval(2))
        // Out of order (sent earlier): ignored by the state, so not charted.
        state.receive(snapshot(elapsed: 3, sentAt: 1.5), at: t0.addingTimeInterval(3))
        #expect(state.history.power.map(\.elapsed) == [1, 2])

        state.mirroringStarted(at: t0.addingTimeInterval(10))
        #expect(state.history.power.isEmpty)
        #expect(state.history.heartRate.isEmpty)
    }
}
