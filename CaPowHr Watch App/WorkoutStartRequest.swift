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
        guard workoutConfiguration.locationType == .indoor else { return nil }
        switch workoutConfiguration.activityType {
        case .cycling: self = .indoorCycle
        case .running: self = .indoorRun
        case .walking: self = .indoorWalk
        case .rowing: self = .indoorRow
        default: return nil
        }
    }
}
