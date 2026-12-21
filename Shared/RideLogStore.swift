//
//  RideLogStore.swift
//  Shared between the watch app and the iOS companion.
//
//  The watch's own mirroring log, because watchOS doesn't keep the app's
//  os_log lines on the device (docs/specs/mirroring-recovery.md, AC10).
//  Pure: keeps the last `maxRides` rides within `maxBytes`. The watch
//  persists it as JSON and shares `exportText`.
//
//  RED-PHASE STUB: beginRide and append are no-ops.
//

import Foundation

struct RideLogStore: Codable, Equatable {
    static let maxRides = 3
    static let maxBytes = 1_000_000

    /// Oldest ride first; each ride's first line is its header.
    private(set) var rides: [[String]] = []

    /// Starts a ride with the header line `ride <ISO 8601 start>`.
    mutating func beginRide(startedAt: Date) {}

    /// Appends a line to the current ride (starting an unnamed one if none).
    mutating func append(_ line: String) {}

    /// Every ride, oldest first, one line per line.
    var exportText: String {
        rides.map { $0.joined(separator: "\n") }.joined(separator: "\n")
    }

    /// UTF-8 size of `exportText`.
    var byteCount: Int { exportText.utf8.count }
}
