//
//  PowerZoneContext.swift
//  Shared between the watch app and the iOS companion.
//
//  What the iPhone learned from Health about power zones, sent to the watch
//  with WatchConnectivity application context and stored there
//  (docs/specs/ios-companion.md, AC12–AC13). Versioned with `v`.
//

import Foundation

struct PowerZoneContext: Codable, Equatable {
    static let currentVersion = 1
    /// Key of the encoded context in the WatchConnectivity application context.
    static let applicationContextKey = "powerZoneContext"

    var v: Int = PowerZoneContext.currentVersion
    /// Health has preferred cycling power zones (the system applies them).
    var hasPreferredPowerZones: Bool
    /// Health's FTP, or 0.95 × best 20-minute power. nil when neither exists.
    var ftpWatts: Double?
    var computedAt: Date

    func encoded() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    /// nil for malformed data or any version other than 1.
    static func decode(_ data: Data) -> PowerZoneContext? {
        guard let context = try? JSONDecoder().decode(PowerZoneContext.self, from: data),
              context.v == currentVersion else { return nil }
        return context
    }
}
