//
//  RideZoneDisplayTests.swift
//  CaPowHr Watch AppTests
//
//  Acceptance tests for docs/specs/ride-zone-bars.md (pure parts). The
//  screens (AC4, AC5) are checked by the existing locked iOS UI test and on
//  the device.
//

import Testing
import Foundation
@testable import CaPowHr_Watch_App

struct RideZoneDisplayTests {

    // MARK: - AC1: time in zone

    @Test("AC1: counts ride time since entering the zone")
    func ac1_countsRideTime() {
        var timer = ZoneTimer()
        timer.update(zone: 3, atElapsed: 100)
        #expect(timer.zoneIndex == 3)
        #expect(timer.seconds(atElapsed: 160) == 60)
    }

    @Test("AC1: each zone keeps its total for the ride; coming back continues it")
    func ac1_totalPerZone() {
        var timer = ZoneTimer()
        timer.update(zone: 3, atElapsed: 100)
        timer.update(zone: 3, atElapsed: 130)
        #expect(timer.seconds(atElapsed: 140) == 40)
        timer.update(zone: 4, atElapsed: 150)
        #expect(timer.seconds(atElapsed: 170) == 20)
        // Back to zone 3: 50 s from before (100–150) plus 10 s now.
        timer.update(zone: 3, atElapsed: 180)
        #expect(timer.seconds(atElapsed: 190) == 60)
        // And zone 4 kept its 30 s (150–180).
        timer.update(zone: 4, atElapsed: 200)
        #expect(timer.seconds(atElapsed: 200) == 30)
    }

    @Test("AC1: no zone gives no time and isn't counted; reset clears every total")
    func ac1_noZone() {
        var timer = ZoneTimer()
        #expect(timer.seconds(atElapsed: 10) == nil)
        timer.update(zone: 2, atElapsed: 10)
        #expect(timer.seconds(atElapsed: 20) == 10)
        timer.update(zone: nil, atElapsed: 30)
        #expect(timer.seconds(atElapsed: 40) == nil)
        // Time with no zone isn't counted; zone 2 continues from 20 s.
        timer.update(zone: 2, atElapsed: 50)
        #expect(timer.seconds(atElapsed: 55) == 25)
        timer.reset()
        #expect(timer.zoneIndex == nil)
        #expect(timer.seconds(atElapsed: 60) == nil)
    }

    @Test("AC1: a 15-minute ride through the zones, with a pause and a gap, never loses zone time")
    func ac1_fifteenMinuteRide() {
        // Each segment runs from `start` (wall second) to the next one.
        let script: [(start: Int, hr: Int?, power: Int?)] = [
            (0, 1, 1), (60, 1, 2), (95, 2, 2), (130, 2, 3), (150, 2, 2), (200, 3, 3),
            (260, 3, 4), (290, 3, 3), (330, 2, 2), (400, 2, nil), (420, 2, 2), (480, 3, 5),
            (510, 4, 6), (540, 4, 4), (600, 3, 3), (660, 2, 2), (720, 1, 1), (780, 2, 3),
            (840, 1, 2)
        ]
        let end = 900
        // Paused for wall seconds 600–659: ride time stays at 600, then runs 60 s behind.
        func elapsed(_ wall: Int) -> Int {
            if (600..<660).contains(wall) { return 600 }
            return wall < 600 ? wall : wall - 60
        }
        func zones(at wall: Int) -> (hr: Int?, power: Int?) {
            let segment = script.last { $0.start <= wall }!
            return (segment.hr, segment.power)
        }

        for kind in ["heart rate", "power"] {
            var timer = ZoneTimer()
            var expected: [Int: Int] = [:]      // ride seconds counted independently
            var highest: [Int: Double] = [:]    // the most each zone has shown
            for wall in 0..<end {
                let pair = zones(at: wall)
                let zone = kind == "power" ? pair.power : pair.hr
                let rideTime = elapsed(wall)
                timer.update(zone: zone, atElapsed: Double(rideTime))
                let shown = timer.seconds(atElapsed: Double(rideTime))
                if let zone {
                    let want = Double(expected[zone, default: 0])
                    #expect(shown == want, "\(kind) zone \(zone) at \(wall) s")
                    #expect((shown ?? -1) >= highest[zone, default: 0], "\(kind) zone \(zone) went back at \(wall) s")
                    highest[zone] = shown
                } else {
                    #expect(shown == nil, "\(kind): no zone at \(wall) s")
                }
                if let zone, wall + 1 < end, elapsed(wall + 1) > rideTime {
                    expected[zone, default: 0] += 1
                }
            }
            // 839 ride seconds are counted (900 wall, less the 60 s pause and the last second); power has 20 s with no zone.
            let total = expected.values.reduce(0, +)
            #expect(total == (kind == "power" ? 819 : 839), "\(kind) total \(total)")
        }
    }

    // MARK: - AC2: the bars

    @Test("AC2: the power bar has 7 blocks in the power colours")
    func ac2_powerBar() {
        let bar = ZoneBarModel.power(ZoneReading(index: 4, count: 7))
        #expect(bar.colors == ZonePalette.power)
        #expect(bar.colors.count == 7)
        #expect(bar.currentIndex == 3)
    }

    @Test("AC2: the heart-rate bar has 5 blocks in Fitness colours")
    func ac2_heartRateBar() {
        let bar = ZoneBarModel.heartRate(ZoneReading(index: 3, count: 5))
        #expect(bar.colors == ZonePalette.heartRate)
        #expect(bar.colors.count == 5)
        #expect(bar.currentIndex == 2)
    }

    @Test("AC2: no zone dims every block; out-of-range zones clamp")
    func ac2_noZoneAndClamping() {
        #expect(ZoneBarModel.power(nil).currentIndex == nil)
        #expect(ZoneBarModel.power(nil).colors.count == 7)
        #expect(ZoneBarModel.heartRate(nil).currentIndex == nil)
        #expect(ZoneBarModel.heartRate(ZoneReading(index: 9, count: 5)).currentIndex == 4)
        #expect(ZoneBarModel.power(ZoneReading(index: 0, count: 7)).currentIndex == 0)
    }

    // MARK: - AC3: text under the bars

    @Test("AC3: time in zone reads like the ride timer, -- with none")
    func ac3_zoneTime() {
        #expect(CompanionFormatter.zoneTime(252) == "4:12")
        #expect(CompanionFormatter.zoneTime(3725) == "1:02:05")
        #expect(CompanionFormatter.zoneTime(0) == "0:00")
        #expect(CompanionFormatter.zoneTime(nil) == "--")
    }

    @Test("AC3: % of FTP and the FTP label, left out without an FTP")
    func ac3_ftp() {
        #expect(CompanionFormatter.percentOfFTP(watts: 182, ftp: 210) == "87%")
        #expect(CompanionFormatter.percentOfFTP(watts: 182, ftp: nil) == nil)
        #expect(CompanionFormatter.percentOfFTP(watts: 182, ftp: 0) == nil)
        #expect(CompanionFormatter.percentOfFTP(watts: nil, ftp: 210) == nil)
        #expect(CompanionFormatter.ftp(210) == "FTP 210 W")
        #expect(CompanionFormatter.ftp(nil) == nil)
    }

    // MARK: - AC6: the message stays compatible

    @Test("AC6: a message without the new values still decodes; with them it round-trips")
    func ac6_snapshotCompatible() throws {
        // A version-1 message as older builds send it (no new keys).
        let old = """
        {"v":1,"sentAt":800000000,"workoutType":"indoorCycle","distanceUnit":"miles",
         "isPaused":false,"elapsedSeconds":60,"powerZoneStatus":"custom"}
        """
        let decoded = try #require(LiveRideSnapshot.decode(Data(old.utf8)))
        #expect(decoded.averageHeartRateBpm == nil)
        #expect(decoded.hrZoneSeconds == nil)
        #expect(decoded.powerZoneSeconds == nil)

        var full = decoded
        full.averageHeartRateBpm = 141
        full.hrZoneSeconds = 587
        full.powerZoneSeconds = 252
        let roundTrip = try #require(LiveRideSnapshot.decode(full.encoded()))
        #expect(roundTrip == full)
        #expect(roundTrip.v == 1)
    }

    // MARK: - AC8: catching up after the background

    @Test("AC8: a snapshot more than 3 s old on arrival is backlog and skipped")
    func ac8_backlog() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        func snapshot(age: TimeInterval) -> LiveRideSnapshot {
            LiveRideSnapshot(sentAt: now.addingTimeInterval(-age), workoutType: "indoorCycle",
                             distanceUnit: "miles", isPaused: false, elapsedSeconds: 60,
                             powerWatts: nil, heartRateBpm: nil, cadenceRpm: nil, speedMps: nil,
                             distanceMeters: nil, activeKcal: nil, hrZone: nil, powerZone: nil,
                             powerZoneStatus: .unavailable)
        }
        #expect(!CompanionRideState.isBacklog(snapshot(age: 0.5), at: now))
        #expect(!CompanionRideState.isBacklog(snapshot(age: 3), at: now))
        #expect(CompanionRideState.isBacklog(snapshot(age: 3.1), at: now))
        #expect(CompanionRideState.isBacklog(snapshot(age: 40), at: now))
        // A watch clock slightly ahead is not backlog.
        #expect(!CompanionRideState.isBacklog(snapshot(age: -1), at: now))
    }

    @Test("AC8: from a batch, only the newest current snapshot is applied")
    func ac8_newestOfBatch() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        func snapshot(age: TimeInterval) -> LiveRideSnapshot {
            LiveRideSnapshot(sentAt: now.addingTimeInterval(-age), workoutType: "indoorCycle",
                             distanceUnit: "miles", isPaused: false, elapsedSeconds: 60 - age,
                             powerWatts: nil, heartRateBpm: nil, cadenceRpm: nil, speedMps: nil,
                             distanceMeters: nil, activeKcal: nil, hrZone: nil, powerZone: nil,
                             powerZoneStatus: .unavailable)
        }
        let batch = [snapshot(age: 30), snapshot(age: 2), snapshot(age: 1), snapshot(age: 20)]
        #expect(CompanionRideState.toApply(batch, at: now) == [snapshot(age: 1)])
        #expect(CompanionRideState.toApply([snapshot(age: 30), snapshot(age: 10)], at: now).isEmpty)
        #expect(CompanionRideState.toApply([], at: now).isEmpty)
    }
}
