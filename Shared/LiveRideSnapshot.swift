//
//  LiveRideSnapshot.swift
//  Shared between the watch app and the iOS companion.
//
//  The live-metrics message the watch sends to the mirrored session on the
//  iPhone about once a second (docs/specs/ios-companion.md, AC1–AC3).
//  Transient: never stored. Versioned with `v`.
//

import Foundation

/// A zone position: 1-based `index` out of `count` zones.
struct ZoneReading: Codable, Equatable {
    var index: Int
    var count: Int
}

/// Where the watch's power zones came from for this ride.
enum PowerZoneStatus: String, Codable, Equatable {
    case system
    case custom
    case ftpPending
    case unavailable
}

struct LiveRideSnapshot: Codable, Equatable {
    static let currentVersion = 1

    var v: Int = LiveRideSnapshot.currentVersion
    var sentAt: Date
    /// `WorkoutType` raw value, e.g. "indoorCycle".
    var workoutType: String
    /// `DistanceUnit` raw value, "miles" or "kilometers".
    var distanceUnit: String
    var isPaused: Bool
    var elapsedSeconds: Double
    var powerWatts: Double?
    var heartRateBpm: Double?
    var cadenceRpm: Double?
    var speedMps: Double?
    var distanceMeters: Double?
    var activeKcal: Double?
    var hrZone: ZoneReading?
    var powerZone: ZoneReading?
    var powerZoneStatus: PowerZoneStatus
    /// Ride average heart rate so far (ride-zone-bars). Optional: older
    /// builds neither send nor read it, and `v` stays 1.
    var averageHeartRateBpm: Double?
    /// Ride seconds (pauses excluded) in the current heart-rate zone.
    var hrZoneSeconds: Double?
    /// Ride seconds (pauses excluded) in the current power zone.
    var powerZoneSeconds: Double?

    /// JSON encoding of the snapshot.
    func encoded() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    /// Decodes a snapshot; nil for malformed data or any version other than 1.
    static func decode(_ data: Data) -> LiveRideSnapshot? {
        guard let snapshot = try? JSONDecoder().decode(LiveRideSnapshot.self, from: data),
              snapshot.v == currentVersion else { return nil }
        return snapshot
    }
}
