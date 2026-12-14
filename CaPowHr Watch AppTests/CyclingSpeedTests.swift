//
//  CyclingSpeedTests.swift
//  CaPowHr Watch AppTests
//
//  Acceptance tests for docs/specs/cycling-speed.md (pure mapping and the write list).
//  AC2's "none before start or after end", AC3's throttle, AC6–AC9 are wiring,
//  project or device checks.
//

import Testing
import Foundation
import HealthKit
@testable import CaPowHr_Watch_App

struct CyclingSpeedTests {

    // MARK: - AC1, AC5: which speed sample each workout writes

    @Test func ac1_indoorRideWritesCyclingSpeed() {
        #expect(SpeedSampleKind.forWorkout(.indoorCycle) == .cycling)
    }

    @Test func ac1_ac5_treadmillsKeepTheirSpeedAndRowingWritesNone() {
        #expect(SpeedSampleKind.forWorkout(.indoorRun) == .running)
        #expect(SpeedSampleKind.forWorkout(.indoorWalk) == .walking)
        #expect(SpeedSampleKind.forWorkout(.indoorRow) == nil)
    }

    // MARK: - AC2: nothing while paused

    @Test func ac2_noSpeedSampleWhilePaused() {
        #expect(SpeedSampleKind.toWrite(for: .indoorCycle, isPaused: true) == nil)
        #expect(SpeedSampleKind.toWrite(for: .indoorRun, isPaused: true) == nil)
        #expect(SpeedSampleKind.toWrite(for: .indoorWalk, isPaused: true) == nil)
    }

    @Test func ac2_speedSampleWhileRiding() {
        #expect(SpeedSampleKind.toWrite(for: .indoorCycle, isPaused: false) == .cycling)
        #expect(SpeedSampleKind.toWrite(for: .indoorRow, isPaused: false) == nil)
    }

    // MARK: - AC3, AC5: the Health type for each kind

    @Test func ac3_cyclingKindWritesCyclingSpeedType() {
        #expect(HealthKitManager.speedTypeIdentifier(for: .cycling) == .cyclingSpeed)
    }

    @Test func ac5_treadmillKindsKeepTheirTypes() {
        #expect(HealthKitManager.speedTypeIdentifier(for: .running) == .runningSpeed)
        #expect(HealthKitManager.speedTypeIdentifier(for: .walking) == .walkingSpeed)
    }

    // MARK: - AC4: write permissions

    @Test func ac4_writePermissionsIncludeCyclingSpeed() {
        #expect(HealthKitManager.writeQuantityTypeIdentifiers.contains(.cyclingSpeed))
    }

    @Test func ac4_writePermissionsKeepTheExistingTypes() {
        let existing: [HKQuantityTypeIdentifier] = [
            .heartRate, .cyclingPower, .cyclingCadence, .activeEnergyBurned,
            .distanceCycling, .distanceWalkingRunning, .runningSpeed, .walkingSpeed,
        ]
        for identifier in existing {
            #expect(HealthKitManager.writeQuantityTypeIdentifiers.contains(identifier), "\(identifier.rawValue)")
        }
    }
}
