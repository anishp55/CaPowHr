//
//  SpeedSampleKind.swift
//  CaPowHr Watch App
//
//  Which speed sample a workout writes to Health (docs/specs/cycling-speed.md).
//  Pure: no HealthKit here; HealthKitManager maps the kind to its quantity type.
//

import Foundation

enum SpeedSampleKind: Equatable {
    case cycling
    case running
    case walking

    /// The speed sample a workout type writes, or nil if it writes none (AC1, AC5).
    static func forWorkout(_ type: WorkoutType) -> SpeedSampleKind? {
        switch type {
        case .indoorCycle: return .cycling
        case .indoorRun: return .running
        case .indoorWalk: return .walking
        case .indoorRow: return nil
        }
    }

    /// The speed sample to write for one speed update: none while paused (AC2).
    static func toWrite(for type: WorkoutType, isPaused: Bool) -> SpeedSampleKind? {
        isPaused ? nil : forWorkout(type)
    }
}
