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
    /// Seconds 21–25 send nothing, so the screen goes stale (> 3 s).
    static let gap = 21...25
    /// Seconds 31–35 are paused.
    static let paused = 31...35
    /// Seconds 41–55 are a Run.
    static let run = 41...55
    static let endAt = 58

    private static var timer: Timer?

    static func startIfRequested(session: CompanionSession) {
        guard UserDefaults.standard.integer(forKey: "companionDemo") == 1, timer == nil else { return }
        PhoneLog.companion.notice("companion demo feed started")
        let start = Date()
        session.applyDemo { $0.mirroringStarted(at: start) }
        var second = 0
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            second += 1
            let now = Date()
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

    /// Fixed values so the UI tests can check exact text:
    /// cycling = 215 W, Z3/7 power, 142 bpm, Z2/5 HR; run = 3.0 m/s.
    static func makeSnapshot(second: Int, sentAt: Date) -> LiveRideSnapshot {
        let isRun = run.contains(second)
        return LiveRideSnapshot(
            sentAt: sentAt,
            workoutType: isRun ? "indoorRun" : "indoorCycle",
            distanceUnit: "miles",
            isPaused: paused.contains(second),
            elapsedSeconds: Double(second),
            powerWatts: isRun ? nil : 215,
            heartRateBpm: 142,
            cadenceRpm: isRun ? nil : 88,
            speedMps: isRun ? 3.0 : 8.13,
            distanceMeters: Double(second) * 8,
            activeKcal: Double(second) * 0.2,
            hrZone: ZoneReading(index: 2, count: 5),
            powerZone: isRun ? nil : ZoneReading(index: 3, count: 7),
            powerZoneStatus: isRun ? .unavailable : .custom
        )
    }
}
#endif
