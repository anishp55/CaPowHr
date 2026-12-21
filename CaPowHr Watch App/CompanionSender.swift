//
//  CompanionSender.swift
//  CaPowHr Watch App
//
//  Builds the live snapshot for the iPhone companion, works out this ride's
//  power-zone status, and handles a ride started from the phone
//  (docs/specs/ios-companion.md, AC9, AC14, AC18, AC20).
//

import Foundation
import HealthKit
#if DEBUG
import os
#endif

extension WorkoutManager {

    /// Power zones apply to cycling only, and only on watchOS 27+.
    static func powerZoneStatus(for type: WorkoutType) -> PowerZonePlan.Status {
        guard type == .indoorCycle else { return .unavailable }
        let zonesAvailable: Bool
        if #available(watchOS 27.0, *) {
            zonesAvailable = true
        } else {
            zonesAvailable = false
        }
        return PowerZonePlan.status(context: AppSettings.powerZoneContext, zonesAvailable: zonesAvailable)
    }

    /// What the watch is showing right now. A metric without a current
    /// reading (never received, or stale for 5 s) is nil, not 0.
    func makeCompanionSnapshot(now: Date = Date()) -> LiveRideSnapshot {
        let type = currentWorkoutType
        let hasPower = lastPowerUpdateAt != nil
        let hasSpeed = lastSpeedUpdateAt != nil

        let cadence: Double?
        let speed: Double?
        switch type {
        case .indoorCycle:
            cadence = lastCadenceUpdateAt != nil ? cyclingCadence : nil
            speed = hasSpeed ? cyclingSpeedMps : nil
        case .indoorRun, .indoorWalk:
            cadence = nil
            speed = hasSpeed ? treadmillSpeedMps : nil
        case .indoorRow:
            cadence = lastStrokeUpdateAt != nil ? rowerStrokeRatePerMinute : nil
            speed = nil
        }

        let status = powerZoneStatus.snapshotStatus
        let showsPowerZone = status == .custom || status == .system

        return LiveRideSnapshot(
            sentAt: now,
            workoutType: type.rawValue,
            distanceUnit: AppSettings.distanceUnit.rawValue,
            isPaused: isWorkoutPaused,
            elapsedSeconds: workoutDuration,
            powerWatts: hasPower ? cyclingPower : nil,
            heartRateBpm: heartRate > 0 ? heartRate : nil,
            cadenceRpm: cadence,
            speedMps: speed,
            distanceMeters: distanceMeters,
            activeKcal: activeEnergyKcal,
            hrZone: heartRateZone,
            powerZone: showsPowerZone ? powerZone : nil,
            powerZoneStatus: status,
            averageHeartRateBpm: averageHeartRateSoFar,
            hrZoneSeconds: heartRateZone == nil ? nil : heartRateZoneTimer.seconds(atElapsed: workoutDuration),
            powerZoneSeconds: showsPowerZone && powerZone != nil ? powerZoneTimer.seconds(atElapsed: workoutDuration) : nil
        )
    }

    /// A ride started from the iPhone (`startWatchApp`). Same path as the
    /// complication deep link; ignored if a workout is active or the type
    /// isn't one of ours.
    func handleStartRequest(_ configuration: HKWorkoutConfiguration) {
        guard let type = WorkoutType(workoutConfiguration: configuration) else {
            #if DEBUG
            CompanionDebugLog.companion.notice("start request ignored: unsupported configuration")
            #endif
            return
        }
        guard !isWorkoutActive else {
            #if DEBUG
            CompanionDebugLog.companion.notice("start request ignored: workout already active")
            #endif
            return
        }
        #if DEBUG
        CompanionDebugLog.companion.notice("start request: \(type.rawValue, privacy: .public)")
        #endif
        startWorkout(type: type, connectIfNeeded: true)
    }
}
