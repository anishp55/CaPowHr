//
//  EffortCalculation.swift
//  CaPowHr Watch App
//
//  Which rides get an effort score and what gets saved
//  (docs/specs/effort-score.md, AC5, AC7, AC8). Pure.
//
//  RED-PHASE STUB: returns nothing.
//

import Foundation

/// One effort sample to relate to the saved workout.
struct EffortSample: Equatable {
    enum Kind: Equatable {
        /// `estimatedWorkoutEffortScore`, like FITIV's.
        case estimate
        /// `workoutEffortScore`, the owner's own rating.
        case rating
    }
    let kind: Kind
    let value: Double
}

enum EffortCalculation {
    /// The calculated score for a stopped ride: bike and rower only.
    static func calculated(for type: WorkoutType, averageHR: Double?, context: EffortContext?) -> Double? { nil }

    /// What Save writes: the calculated value as an estimate, plus the
    /// chosen value as a rating if it differs. Auto-save passes
    /// `chosen == calculated`.
    static func samples(calculated: Double?, chosen: Double?) -> [EffortSample] { [] }
}
