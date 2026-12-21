//
//  EffortScore.swift
//  Shared between the watch app and the iOS companion.
//
//  FITIV's effort estimate: a straight line in heart-rate reserve
//  (docs/specs/effort-score.md, AC1, AC6).
//
//  RED-PHASE STUB: returns nothing.
//

import Foundation

enum EffortScore {
    static let range: ClosedRange<Double> = 1...10
    static let step: Double = 0.5
    /// The value a first tap gives when there's no score.
    static let defaultValue: Double = 5

    /// `11 × HRR − 3`, rounded to the nearest 0.5, clamped to 1–10; nil if any
    /// input is missing, max ≤ rest, or avg ≤ 0.
    static func estimate(averageHR: Double?, restingHR: Double?, maxHR: Double?) -> Double? { nil }

    /// The picker after `steps` taps (+1 or −1 each): 0.5 per tap within
    /// 1–10; with no value, any tap gives `defaultValue`.
    static func adjusted(_ value: Double?, steps: Int) -> Double { 0 }
}
