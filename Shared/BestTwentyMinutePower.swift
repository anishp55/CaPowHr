//
//  BestTwentyMinutePower.swift
//  Shared between the watch app and the iOS companion.
//
//  Best 20-minute power from cycling-power samples, and the FTP estimate
//  derived from it (docs/specs/ios-companion.md, AC11).
//

import Foundation

struct PowerSample: Equatable {
    var date: Date
    var watts: Double
}

enum BestTwentyMinutePower {
    static let window: TimeInterval = 20 * 60
    /// A gap between samples longer than this counts as 0 W.
    static let maxGap: TimeInterval = 5
    static let ftpFraction = 0.95

    /// Highest time-weighted mean power over any 20-minute window. Each
    /// sample's watts hold until the next sample (0 W across a gap over
    /// `maxGap`). nil when the samples span less than 20 minutes. Input order
    /// doesn't matter.
    static func best(samples: [PowerSample]) -> Double? {
        // STUB (red phase): implemented in plan task 5.
        nil
    }

    /// FTP estimate: 95% of the best 20-minute power.
    static func ftp(fromBest best: Double) -> Double {
        // STUB (red phase): implemented in plan task 5.
        0
    }
}
