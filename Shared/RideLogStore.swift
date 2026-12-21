//
//  RideLogStore.swift
//  Shared between the watch app and the iOS companion.
//
//  The watch's own mirroring log, because watchOS doesn't keep the app's
//  os_log lines on the device (docs/specs/mirroring-recovery.md, AC10).
//  Pure: keeps the last `maxRides` rides within `maxBytes`. The watch
//  persists it as JSON and shares `exportText`.
//

import Foundation

struct RideLogStore: Codable, Equatable {
    static let maxRides = 3
    static let maxBytes = 1_000_000

    /// Oldest ride first; each ride's first line is its header.
    private(set) var rides: [[String]] = []
    /// UTF-8 size of `exportText`, kept up to date so appends stay cheap.
    private(set) var byteCount = 0

    /// Starts a ride with the header line `ride <ISO 8601 start>`.
    mutating func beginRide(startedAt: Date) {
        addRide(header: "ride " + ISO8601DateFormatter().string(from: startedAt))
        while rides.count > Self.maxRides { dropOldestRide() }
        trim()
    }

    /// Appends a line to the current ride (starting an unnamed one if none).
    mutating func append(_ line: String) {
        if rides.isEmpty { addRide(header: "ride (start not recorded)") }
        rides[rides.count - 1].append(line)
        byteCount += line.utf8.count + 1
        trim()
    }

    /// Every ride, oldest first, one line per line.
    var exportText: String {
        rides.map { $0.joined(separator: "\n") }.joined(separator: "\n")
    }

    // MARK: - Private

    private mutating func addRide(header: String) {
        byteCount += header.utf8.count + (rides.isEmpty ? 0 : 1)
        rides.append([header])
    }

    private mutating func dropOldestRide() {
        let dropped = rides.removeFirst()
        byteCount -= Self.size(of: dropped) + (rides.isEmpty ? 0 : 1)
    }

    /// Drops whole old rides first, then the current ride's oldest lines
    /// (never its header), until the export fits in `maxBytes`.
    private mutating func trim() {
        while byteCount > Self.maxBytes {
            if rides.count > 1 {
                dropOldestRide()
            } else if rides.count == 1, rides[0].count > 1 {
                let dropped = rides[0].remove(at: 1)
                byteCount -= dropped.utf8.count + 1
            } else {
                break
            }
        }
    }

    private static func size(of ride: [String]) -> Int {
        ride.reduce(0) { $0 + $1.utf8.count } + max(ride.count - 1, 0)
    }
}
