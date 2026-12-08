//
//  PowerZonePlan.swift
//  Shared between the watch app and the iOS companion.
//
//  Which power zones a cycling workout uses, and the custom boundaries
//  (docs/specs/ios-companion.md, AC9–AC10).
//

import Foundation

enum PowerZonePlan {
    enum Status: Equatable {
        /// Zones aren't available (below watchOS 27).
        case unavailable
        /// Health has preferred cycling power zones; set nothing.
        case system
        /// Set custom zones from this FTP before collection starts.
        case custom(ftpWatts: Double)
        /// No usable FTP yet.
        case ftpPending
    }

    /// An FTP below this is treated as no FTP.
    static let minimumFTPWatts: Double = 50

    /// Upper bounds of zones 1–6 as fractions of FTP; zone 7 is open-ended.
    static let boundaryFractions: [Double] = [0.55, 0.75, 0.90, 1.05, 1.20, 1.50]

    static func status(context: PowerZoneContext?, zonesAvailable: Bool) -> Status {
        guard zonesAvailable else { return .unavailable }
        guard let context else { return .ftpPending }
        if context.hasPreferredPowerZones { return .system }
        if let ftp = context.ftpWatts, ftp.isFinite, ftp >= minimumFTPWatts {
            return .custom(ftpWatts: ftp)
        }
        return .ftpPending
    }

    /// Zone boundaries in whole watts, ascending (6 boundaries = 7 zones).
    static func boundaries(ftpWatts: Double) -> [Double] {
        boundaryFractions.map { ($0 * ftpWatts).rounded() }
    }
}

extension PowerZonePlan.Status {
    /// The status as carried in `LiveRideSnapshot`.
    var snapshotStatus: PowerZoneStatus {
        switch self {
        case .unavailable: return .unavailable
        case .system: return .system
        case .custom: return .custom
        case .ftpPending: return .ftpPending
        }
    }
}
