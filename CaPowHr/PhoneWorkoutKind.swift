//
//  PhoneWorkoutKind.swift
//  CaPowHr (iOS companion)
//
//  The four workouts the phone can start, and how the ride screen treats
//  each (docs/specs/ios-companion.md, AC22, AC23). Raw values match the
//  watch's `WorkoutType` raw values carried in `LiveRideSnapshot`.
//

import HealthKit

enum PhoneWorkoutKind: String, CaseIterable, Identifiable {
    case ride = "indoorCycle"
    case run = "indoorRun"
    case walk = "indoorWalk"
    case row = "indoorRow"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ride: return "Ride"
        case .run: return "Run"
        case .walk: return "Walk"
        case .row: return "Row"
        }
    }

    var activityType: HKWorkoutActivityType {
        switch self {
        case .ride: return .cycling
        case .run: return .running
        case .walk: return .walking
        case .row: return .rowing
        }
    }

    /// Ride and Row lead with power; Run and Walk lead with speed (AC23).
    var leadsWithPower: Bool {
        self == .ride || self == .row
    }

    var configuration: HKWorkoutConfiguration {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType
        configuration.locationType = .indoor
        return configuration
    }

    /// Unknown raw values (a newer watch) are shown like a ride.
    init(snapshotRaw: String) {
        self = PhoneWorkoutKind(rawValue: snapshotRaw) ?? .ride
    }
}
