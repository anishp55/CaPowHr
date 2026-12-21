//
//  ZoneTimer.swift
//  Shared between the watch app and the iOS companion.
//
//  Total ride time in each zone, read for the current one
//  (docs/specs/ride-zone-bars.md, AC1). Pure:
//  fed the zone and the ride's elapsed time (pauses excluded), so paused
//  time never counts.
//

import Foundation

struct ZoneTimer: Equatable {
    /// The current 1-based zone, or nil.
    private(set) var zoneIndex: Int?
    private var enteredAtElapsed: Double?
    /// Seconds banked in each zone before the current stretch.
    private var totals: [Int: Double] = [:]

    /// Records the zone at this ride time. Leaving a zone banks the stretch
    /// in its total; the same zone changes nothing.
    mutating func update(zone: Int?, atElapsed elapsed: Double) {
        guard zone != zoneIndex else { return }
        if let current = zoneIndex, let entered = enteredAtElapsed {
            totals[current, default: 0] += max(0, elapsed - entered)
        }
        zoneIndex = zone
        enteredAtElapsed = zone == nil ? nil : elapsed
    }

    /// The current zone's total for the ride at this ride time; nil with no zone.
    func seconds(atElapsed elapsed: Double) -> Double? {
        guard let zoneIndex, let enteredAtElapsed else { return nil }
        return totals[zoneIndex, default: 0] + max(0, elapsed - enteredAtElapsed)
    }

    mutating func reset() {
        self = ZoneTimer()
    }
}
