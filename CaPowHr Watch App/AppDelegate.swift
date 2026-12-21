//
//  AppDelegate.swift
//  CaPowHr Watch App
//
//  Owns the WorkoutManager so a ride started from the iPhone reaches it even
//  when the system launches the app with no UI on screen yet
//  (docs/specs/ios-companion.md, AC13, AC20).
//

import WatchKit
import HealthKit

final class AppDelegate: NSObject, WKApplicationDelegate {
    let workoutManager = WorkoutManager()
    private let zoneContextReceiver = ZoneContextReceiver()

    func applicationDidFinishLaunching() {
        zoneContextReceiver.onMirroringRequest = { [weak self] request in
            self?.workoutManager.handleMirroringRequest(request)
        }
        zoneContextReceiver.activate()
    }

    /// Called when the iPhone starts a workout with `startWatchApp(toHandle:)`.
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        DispatchQueue.main.async {
            self.workoutManager.handleStartRequest(workoutConfiguration)
        }
    }
}
