//
//  CompanionDemoFeed.swift
//  CaPowHr (iOS companion)
//
//  DEBUG only. With launch argument `-companionDemo 1`, feeds a canned 60 s
//  ride into `CompanionRideState` with no watch: live cycling, a 5 s gap
//  (stale), a pause, Run snapshots (speed hero) and the end of the ride
//  (docs/specs/ios-companion.md, AC25; used by the UI tests, AC31).
//

#if DEBUG
import Foundation

enum CompanionDemoFeed {
    /// Seconds 21–28 send nothing, so the screen is stale from ~24 s to 29 s
    /// (long enough for the UI tests to see it).
    static let gap = 21...28
    /// Seconds 33–38 are paused.
    static let paused = 33...38
    /// Seconds 43–56 are a Run.
    static let run = 43...56
    static let endAt = 60

    private static var timer: Timer?

    static func startIfRequested(session: CompanionSession) {
        guard UserDefaults.standard.integer(forKey: "companionDemo") == 1, timer == nil else { return }
        PhoneLog.companion.notice("companion demo feed started")
        let start = Date()
        session.applyDemo { $0.mirroringStarted(at: start) }
        session.ftpWatts = 200
        var second = 0
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            second += 1
            let now = Date()
            // The app's own zone context (no FTP in the simulator) would clear it.
            session.ftpWatts = 200
            if second >= endAt {
                session.applyDemo { $0.sessionEnded() }
                t.invalidate()
                timer = nil
                PhoneLog.companion.notice("companion demo feed ended")
                return
            }
            if !gap.contains(second) {
                let snapshot = makeSnapshot(second: second, sentAt: now)
                session.applyDemo { $0.receive(snapshot, at: now) }
            }
            session.applyDemo { $0.tick(now: now) }
        }
    }

    /// Power sweeps 100–250 W across power zones (FTP 200), and heart rate
    /// moves between 116 and 140 bpm across HR zones 1 and 2 (the owner's
    /// Apple zones: Z2 is 132–142), so the graphs show their colours (AC36).
    static func makeSnapshot(second: Int, sentAt: Date) -> LiveRideSnapshot {
        let isRun = run.contains(second)
        let t = Double(second)
        let watts = (175 + 75 * sin(t / 5)).rounded()
        let bpm = (128 + 12 * sin(t / 8)).rounded()
        return LiveRideSnapshot(
            sentAt: sentAt,
            workoutType: isRun ? "indoorRun" : "indoorCycle",
            distanceUnit: "miles",
            isPaused: paused.contains(second),
            elapsedSeconds: t,
            powerWatts: isRun ? nil : watts,
            heartRateBpm: bpm,
            cadenceRpm: isRun ? nil : 88,
            speedMps: isRun ? 3.0 : 8.13,
            distanceMeters: t * 8,
            activeKcal: t * 0.2,
            hrZone: ZoneReading(index: zoneIndex(bpm, upperBounds: [131, 142, 153, 164]), count: 5),
            powerZone: isRun ? nil : ZoneReading(index: zoneIndex(watts, upperBounds: PowerZonePlan.boundaries(ftpWatts: 200)), count: 7),
            powerZoneStatus: isRun ? .unavailable : .custom,
            averageHeartRateBpm: 135,
            hrZoneSeconds: t.truncatingRemainder(dividingBy: 90),
            powerZoneSeconds: isRun ? nil : t.truncatingRemainder(dividingBy: 45)
        )
    }

    /// 1-based zone: one more than the number of upper bounds at or below the value.
    private static func zoneIndex(_ value: Double, upperBounds: [Double]) -> Int {
        upperBounds.filter { value >= $0 }.count + 1
    }
}
#endif
