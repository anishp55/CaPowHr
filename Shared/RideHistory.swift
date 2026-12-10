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

    /// Adds the snapshot's power and HR (see AC35 for what's skipped).
    mutating func append(_ snapshot: LiveRideSnapshot) {
        // STUB (red phase): implemented after the tests are locked.
    }

    /// Splits a series wherever consecutive points are more than `maxGap` apart.
    static func segments(_ points: [ChartPoint]) -> [[ChartPoint]] {
        // STUB (red phase): implemented after the tests are locked.
        []
    }
}
