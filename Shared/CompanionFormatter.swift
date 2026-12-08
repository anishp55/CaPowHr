//
//  CompanionFormatter.swift
//  Shared between the watch app and the iOS companion.
//
//  Text for the iPhone ride screen (docs/specs/ios-companion.md, AC8).
//  Not localized: fixed formats, "--" for a missing value.
//

import Foundation

enum CompanionFormatter {
    static let missing = "--"

    /// "123 W"
    static func power(_ watts: Double?) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "142 bpm"
    static func heartRate(_ bpm: Double?) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "85 rpm"
    static func cadence(_ rpm: Double?) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "18.2 mph" or "29.3 km/h", by `DistanceUnit` raw value (unknown = miles).
    static func speed(_ metersPerSecond: Double?, unitRaw: String) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "9.71 mi" or "15.63 km", by `DistanceUnit` raw value (unknown = miles).
    static func distance(_ meters: Double?, unitRaw: String) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "1:02:05", or "2:05" under an hour.
    static func elapsed(_ seconds: Double) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "312 kcal"
    static func calories(_ kcal: Double?) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// "Z3"
    static func zone(_ zone: ZoneReading?) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }

    /// The power zone label: "Z3", "FTP pending", or "--".
    static func powerZone(_ zone: ZoneReading?, status: PowerZoneStatus) -> String {
        // STUB (red phase): implemented in plan task 3.
        ""
    }
}
