//
//  RideHistory.swift
//  Shared between the watch app and the iOS companion.
//
//  The last 10 minutes of power and heart rate for the phone's line graphs
//  (docs/specs/ios-companion.md, AC35–AC36).
//

import Foundation

struct ChartPoint: Equatable {
    /// Ride time in seconds (the snapshot's `elapsedSeconds`).
    var elapsed: Double
    var value: Double
    var zone: ZoneReading?
}

struct RideHistory: Equatable {
    /// Points older than this, relative to the newest, are dropped.
    static let window: TimeInterval = 10 * 60
    /// Consecutive points further apart than this draw as a gap.
    static let maxGap: TimeInterval = 5

    private(set) var power: [ChartPoint] = []
    private(set) var heartRate: [ChartPoint] = []
    private var lastElapsed: Double?

    /// Adds the snapshot's power and HR (see AC35 for what's skipped).
    mutating func append(_ snapshot: LiveRideSnapshot) {
        guard !snapshot.isPaused else { return }
        let elapsed = snapshot.elapsedSeconds
        if let last = lastElapsed {
            if elapsed == last { return }
            if elapsed < last {
                // The ride clock went backwards: a new ride.
                power.removeAll()
                heartRate.removeAll()
            }
        }
        lastElapsed = elapsed

        if let watts = snapshot.powerWatts {
            power.append(ChartPoint(elapsed: elapsed, value: watts, zone: snapshot.powerZone))
        }
        if let bpm = snapshot.heartRateBpm {
            heartRate.append(ChartPoint(elapsed: elapsed, value: bpm, zone: snapshot.hrZone))
        }

        let cutoff = elapsed - Self.window
        if let keep = power.firstIndex(where: { $0.elapsed >= cutoff }) {
            power.removeFirst(keep)
        }
        if let keep = heartRate.firstIndex(where: { $0.elapsed >= cutoff }) {
            heartRate.removeFirst(keep)
        }
    }

    /// Splits a series wherever consecutive points are more than `maxGap` apart.
    static func segments(_ points: [ChartPoint]) -> [[ChartPoint]] {
        var result: [[ChartPoint]] = []
        var current: [ChartPoint] = []
        for point in points {
            if let previous = current.last, point.elapsed - previous.elapsed > maxGap {
                result.append(current)
                current = []
            }
            current.append(point)
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}
