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

    private static let metersPerMile = 1609.344
    private static let mphPerMps = 3600.0 / 1609.344
    private static let kmhPerMps = 3.6
    /// `DistanceUnit.kilometers` raw value; anything else is shown in miles.
    private static let kilometersRaw = "kilometers"

    /// "123 W"
    static func power(_ watts: Double?) -> String {
        whole(watts, unit: "W")
    }

    /// "142 bpm"
    static func heartRate(_ bpm: Double?) -> String {
        whole(bpm, unit: "bpm")
    }

    /// "85 rpm"
    static func cadence(_ rpm: Double?) -> String {
        whole(rpm, unit: "rpm")
    }

    /// "18.2 mph" or "29.3 km/h", by `DistanceUnit` raw value (unknown = miles).
    static func speed(_ metersPerSecond: Double?, unitRaw: String) -> String {
        guard let metersPerSecond, metersPerSecond.isFinite else { return missing }
        if unitRaw == kilometersRaw {
            return String(format: "%.1f km/h", metersPerSecond * kmhPerMps)
        }
        return String(format: "%.1f mph", metersPerSecond * mphPerMps)
    }

    /// "9.71 mi" or "15.63 km", by `DistanceUnit` raw value (unknown = miles).
    static func distance(_ meters: Double?, unitRaw: String) -> String {
        guard let meters, meters.isFinite else { return missing }
        if unitRaw == kilometersRaw {
            return String(format: "%.2f km", meters / 1000)
        }
        return String(format: "%.2f mi", meters / metersPerMile)
    }

    /// "1:02:05", or "2:05" under an hour. Seconds round down.
    static func elapsed(_ seconds: Double) -> String {
        let total = seconds.isFinite ? Int(max(0, seconds).rounded(.down)) : 0
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// "312 kcal"
    static func calories(_ kcal: Double?) -> String {
        whole(kcal, unit: "kcal")
    }

    /// "Z3"
    static func zone(_ zone: ZoneReading?) -> String {
        guard let zone else { return missing }
        return "Z\(zone.index)"
    }

    /// The power zone label: "Z3", "FTP pending", or "--".
    static func powerZone(_ zone: ZoneReading?, status: PowerZoneStatus) -> String {
        if status == .ftpPending { return "FTP pending" }
        return self.zone(zone)
    }

    /// Time in the current zone, "4:12" (as `elapsed`); "--" with none
    /// (ride-zone-bars AC3).
    static func zoneTime(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite else { return missing }
        return elapsed(seconds)
    }

    /// Watts as a share of FTP, "87%"; nil without both (ride-zone-bars AC3).
    static func percentOfFTP(watts: Double?, ftp: Double?) -> String? {
        guard let watts, watts.isFinite, let ftp, ftp.isFinite, ftp > 0 else { return nil }
        return "\(Int((watts / ftp * 100).rounded()))%"
    }

    /// "FTP 210 W"; nil without an FTP (ride-zone-bars AC3).
    static func ftp(_ watts: Double?) -> String? {
        guard let watts, watts.isFinite, watts > 0 else { return nil }
        return "FTP \(Int(watts.rounded())) W"
    }

    private static func whole(_ value: Double?, unit: String) -> String {
        guard let value, value.isFinite else { return missing }
        return "\(Int(value.rounded())) \(unit)"
    }
}
