//
//  ZoneTimer.swift
//  Shared between the watch app and the iOS companion.
//
//  Ride time in the current zone (docs/specs/ride-zone-bars.md, AC1). Pure:
//  fed the zone and the ride's elapsed time (pauses excluded), so paused
//  time never counts.
//
//  RED-PHASE STUB: never tracks anything.
//

import Foundation

struct ZoneTimer: Equatable {
    /// The current 1-based zone, or nil.
    private(set) var zoneIndex: Int?

    /// Records the zone at this ride time. A different zone (or none)
    /// restarts the count; the same zone keeps it.
    mutating func update(zone: Int?, atElapsed elapsed: Double) {}

    /// Seconds in the current zone at this ride time; nil with no zone.
    func seconds(atElapsed elapsed: Double) -> Double? { nil }

    mutating func reset() {}
}
