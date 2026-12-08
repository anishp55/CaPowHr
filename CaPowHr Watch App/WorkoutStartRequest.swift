//
//  WorkoutStartRequest.swift
//  CaPowHr Watch App
//
//  Maps a workout configuration sent by the iPhone (startWatchApp) to the
//  workout type to start (docs/specs/ios-companion.md, AC19).
//

import HealthKit

extension WorkoutType {
    /// Indoor cycling, running, walking and rowing map to the four workout
    /// types; anything else (including outdoor) is nil.
    init?(workoutConfiguration: HKWorkoutConfiguration) {
        // STUB (red phase): implemented in plan task 6.
        return nil
    }
}
