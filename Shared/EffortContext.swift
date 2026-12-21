//
//  EffortContext.swift
//  Shared between the watch app and the iOS companion.
//
//  Max and resting heart rate the iPhone read from Health, sent to the watch
//  in the application context next to `PowerZoneContext`
//  (docs/specs/effort-score.md, AC3, AC4). Versioned with `v`.
//

import Foundation

struct EffortContext: Codable, Equatable {
    static let currentVersion = 1
    /// Key of the encoded context in the WatchConnectivity application context.
    static let applicationContextKey = "effortContext"

    var v: Int = EffortContext.currentVersion
    /// Always "effort"; keeps other contexts from decoding as this one.
    var kind: String = "effort"
    /// Highest heart rate in Health over the last 12 months, bpm.
    var maxHR: Double?
    /// The latest resting heart rate (last 2 days), bpm.
    var restingHR: Double?
    var computedAt: Date

    func encoded() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    /// nil for malformed data, another kind, or any version other than 1.
    static func decode(_ data: Data) -> EffortContext? {
        guard let context = try? JSONDecoder().decode(EffortContext.self, from: data),
              context.v == currentVersion,
              context.kind == "effort" else { return nil }
        return context
    }
}
