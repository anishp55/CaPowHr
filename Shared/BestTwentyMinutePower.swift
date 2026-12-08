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
        let sorted = samples
            .filter { $0.watts.isFinite }
            .sorted { $0.date < $1.date }
        guard sorted.count >= 2, let first = sorted.first, let last = sorted.last else { return nil }

        // Times in seconds from the first sample, to keep precision.
        let times = sorted.map { $0.date.timeIntervalSince(first.date) }
        let end = last.date.timeIntervalSince(first.date)
        guard end >= window else { return nil }

        // Watts held on each segment [times[i], times[i + 1]], and the energy
        // integrated up to each sample.
        var segmentWatts = [Double](repeating: 0, count: sorted.count)
        var energy = [Double](repeating: 0, count: sorted.count)
        for i in 0..<(sorted.count - 1) {
            let span = times[i + 1] - times[i]
            segmentWatts[i] = span <= maxGap ? max(0, sorted[i].watts) : 0
            energy[i + 1] = energy[i] + segmentWatts[i] * span
        }

        // Energy from the first sample up to time x (0 ≤ x ≤ end).
        func energyUpTo(_ x: Double) -> Double {
            // Last index whose time is ≤ x.
            var low = 0
            var high = times.count - 1
            while low < high {
                let mid = (low + high + 1) / 2
                if times[mid] <= x { low = mid } else { high = mid - 1 }
            }
            return energy[low] + (x - times[low]) * segmentWatts[low]
        }

        // The windowed energy is piecewise linear in the start time, so its
        // maximum is at a start where the window's start or end meets a sample.
        let latestStart = end - window
        var starts: [Double] = [0, latestStart]
        for t in times {
            if t <= latestStart { starts.append(t) }
            if t - window >= 0 { starts.append(t - window) }
        }

        var bestEnergy = -Double.infinity
        for start in starts {
            let clamped = min(max(start, 0), latestStart)
            bestEnergy = max(bestEnergy, energyUpTo(clamped + window) - energyUpTo(clamped))
        }
        return bestEnergy / window
    }

    /// FTP estimate: 95% of the best 20-minute power.
    static func ftp(fromBest best: Double) -> Double {
        best * ftpFraction
    }
}
