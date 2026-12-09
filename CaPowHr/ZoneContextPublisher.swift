//
//  ZoneContextPublisher.swift
//  CaPowHr (iOS companion)
//
//  Reads Health to work out the power-zone context (preferred zones, FTP or
//  95% of the best 20 minutes) and sends it to the watch with
//  WatchConnectivity application context (docs/specs/ios-companion.md,
//  AC13, AC30).
//

import Foundation
import HealthKit
import WatchConnectivity
#if DEBUG
import os
#endif

final class ZoneContextPublisher: NSObject, WCSessionDelegate {
    private let healthStore: HKHealthStore
    /// Cycling workouts older than this are ignored for the best-20 estimate.
    private static let lookback: TimeInterval = 90 * 24 * 3600
    private var isPublishing = false
    #if DEBUG && targetEnvironment(simulator)
    /// Simulator stand-in for mirroring (AC33): messages from the watch.
    var onSimulatorMessage: (([String: Any]) -> Void)?
    #endif

    init(healthStore: HKHealthStore) {
        self.healthStore = healthStore
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Recomputes the context and sends it. Called at launch, when the app
    /// becomes active, and after a mirrored ride ends (AC13).
    func publish() {
        guard !isPublishing else { return }
        isPublishing = true
        Task {
            let context = await makeContext()
            await MainActor.run {
                self.send(context)
                self.isPublishing = false
            }
        }
    }

    // MARK: - Building the context

    private func makeContext() async -> PowerZoneContext {
        #if DEBUG
        // AC30: a fixed FTP instead of Health (0 means no FTP).
        if UserDefaults.standard.object(forKey: "zoneContextFTP") != nil {
            let watts = UserDefaults.standard.double(forKey: "zoneContextFTP")
            return PowerZoneContext(hasPreferredPowerZones: false, ftpWatts: watts > 0 ? watts : nil, computedAt: Date())
        }
        #endif
        let preferred = await hasPreferredPowerZones()
        var ftp = await healthFTP()
        if ftp == nil, let best = await bestTwentyMinutePower() {
            ftp = BestTwentyMinutePower.ftp(fromBest: best)
        }
        return PowerZoneContext(hasPreferredPowerZones: preferred, ftpWatts: ftp, computedAt: Date())
    }

    private func hasPreferredPowerZones() async -> Bool {
        guard #available(iOS 27.0, *) else { return false }
        let configuration = try? await healthStore.preferredWorkoutZoneConfiguration(for: HKQuantityType(.cyclingPower))
        return configuration != nil
    }

    /// The most recent Cycling FTP sample in Health, in watts.
    private func healthFTP() async -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.cyclingFunctionalThresholdPower))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        guard let sample = try? await descriptor.result(for: healthStore).first else { return nil }
        let watts = sample.quantity.doubleValue(for: .watt())
        return watts > 0 ? watts : nil
    }

    /// Best 20-minute power over cycling workouts from the last 90 days,
    /// worked out per workout (AC11).
    private func bestTwentyMinutePower() async -> Double? {
        let since = Date().addingTimeInterval(-Self.lookback)
        let workoutPredicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForWorkouts(with: .cycling),
            HKQuery.predicateForSamples(withStart: since, end: nil)
        ])
        let workoutsQuery = HKSampleQueryDescriptor(
            predicates: [.workout(workoutPredicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)]
        )
        guard let workouts = try? await workoutsQuery.result(for: healthStore) else { return nil }

        var best: Double?
        for workout in workouts {
            let powerQuery = HKSampleQueryDescriptor(
                predicates: [.quantitySample(
                    type: HKQuantityType(.cyclingPower),
                    predicate: HKQuery.predicateForObjects(from: workout)
                )],
                sortDescriptors: [SortDescriptor(\.startDate)]
            )
            guard let samples = try? await powerQuery.result(for: healthStore) else { continue }
            let power = samples.map {
                PowerSample(date: $0.startDate, watts: $0.quantity.doubleValue(for: .watt()))
            }
            if let workoutBest = BestTwentyMinutePower.best(samples: power) {
                best = max(best ?? 0, workoutBest)
            }
        }
        return best
    }

    // MARK: - Sending

    private func send(_ context: PowerZoneContext) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated else {
            #if DEBUG
            PhoneLog.zones.notice("zone context not sent: watch session not active")
            #endif
            return
        }
        do {
            try session.updateApplicationContext([PowerZoneContext.applicationContextKey: context.encoded()])
            #if DEBUG
            PhoneLog.zones.notice("zone context sent: preferred=\(context.hasPreferredPowerZones, privacy: .public) ftp=\(context.ftpWatts ?? -1, privacy: .public)")
            #endif
        } catch {
            #if DEBUG
            PhoneLog.zones.error("zone context send failed: \(error.localizedDescription, privacy: .public)")
            #endif
        }
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        // Publish once the session can carry it (the launch publish may have
        // run before activation finished).
        if activationState == .activated {
            DispatchQueue.main.async { self.publish() }
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        onSimulatorMessage?(message)
    }
    #endif

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Switching watches: reactivate for the new one.
        session.activate()
    }
}
