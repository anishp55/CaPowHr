//
//  CompanionSession.swift
//  CaPowHr (iOS companion)
//
//  Receives the mirrored workout session from the watch, feeds snapshots
//  into `CompanionRideState`, starts rides on the watch, and asks for Health
//  permissions (docs/specs/ios-companion.md, AC16, AC21, AC22, AC29).
//

import Foundation
import HealthKit
#if DEBUG
import os

enum PhoneLog {
    static let companion = Logger(subsystem: "capowhr", category: "companion")
    static let zones = Logger(subsystem: "capowhr", category: "zones")
}
#endif

final class CompanionSession: NSObject, ObservableObject {
    let healthStore = HKHealthStore()

    @Published private(set) var state = CompanionRideState()
    /// Shown on the start screen when the watch couldn't be started (AC22).
    @Published var startError: String?
    /// The FTP in the last zone context sent to the watch (ride-zone-bars AC4).
    @Published var ftpWatts: Double?

    /// Called on the main thread when a mirrored ride ends (AC13 refresh).
    var onRideEnded: (() -> Void)?

    private var mirroredSession: HKWorkoutSession?
    private var tickTimer: Timer?

    // MARK: - Launch

    /// Must run at launch: the system may launch the app in the background
    /// just to deliver a mirrored session (AC21).
    func activate() {
        healthStore.workoutSessionMirroringStartHandler = { [weak self] session in
            DispatchQueue.main.async { self?.attach(session) }
        }
        #if DEBUG
        scheduleDebugAutoStart()
        #endif
    }

    /// Phone-side Health permissions (AC16). Shows the sheet only the first time.
    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
        let read: Set<HKObjectType> = [
            HKObjectType.workoutType(),
            HKQuantityType(.cyclingPower),
            HKQuantityType(.cyclingFunctionalThresholdPower),
            // effort-score AC4: max and resting HR for the watch's effort estimate.
            HKQuantityType(.heartRate),
            HKQuantityType(.restingHeartRate)
        ]
        do {
            try await healthStore.requestAuthorization(toShare: share, read: read)
        } catch {
            #if DEBUG
            PhoneLog.companion.error("health authorization failed: \(error.localizedDescription, privacy: .public)")
            #endif
        }
    }

    // MARK: - Start a ride on the watch (AC22)

    func startRide(_ kind: PhoneWorkoutKind) {
        startError = nil
        healthStore.startWatchApp(with: kind.configuration) { [weak self] success, error in
            #if DEBUG
            PhoneLog.companion.notice("startWatchApp \(kind.rawValue, privacy: .public): success=\(success, privacy: .public) \(error?.localizedDescription ?? "", privacy: .public)")
            #endif
            guard !success else { return }
            DispatchQueue.main.async {
                self?.startError = "Couldn't reach the watch: \(error?.localizedDescription ?? "unknown error")"
            }
        }
    }

    // MARK: - Mirrored session

    private func attach(_ session: HKWorkoutSession) {
        mirroredSession = session
        session.delegate = self
        // Mid-ride (a reconnect, or after the fallback) keep the ride (mirroring-recovery AC7).
        state.mirroredSessionArrived(at: Date())
        startTicking()
        #if DEBUG
        PhoneLog.companion.notice("mirrored session received")
        #endif
    }

    private func startTicking() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.state.tick(now: Date())
        }
    }

    private func endRide() {
        guard state.keepsScreenAwake else { return }
        state.sessionEnded()
        tickTimer?.invalidate()
        tickTimer = nil
        mirroredSession = nil
        #if DEBUG
        PhoneLog.companion.notice("ride ended")
        #endif
        onRideEnded?()
    }

    /// "Done" on the ended screen: back to the start screen.
    func dismissEndedRide() {
        if case .ended = state.phase {
            state = CompanionRideState()
        }
    }

    // MARK: - WatchConnectivity snapshots (mirroring-recovery AC6; AC33 in the simulator)

    /// A WatchConnectivity message from the watch, treated like
    /// mirrored-session data: the device fallback when mirroring is down,
    /// or the simulator stand-in. Duplicates of mirrored snapshots are
    /// dropped by `sentAt` (ios-companion AC7).
    func receiveWatchMessage(_ message: [String: Any]) {
        if message[CompanionMessageTransport.endedKey] != nil {
            endRide()
            return
        }
        var snapshotData = message[CompanionMessageTransport.snapshotKey] as? Data
        #if DEBUG && targetEnvironment(simulator)
        if message[SimulatorCompanionTransport.endedKey] != nil {
            endRide()
            return
        }
        if snapshotData == nil {
            snapshotData = message[SimulatorCompanionTransport.snapshotKey] as? Data
        }
        #endif
        guard let data = snapshotData, let snapshot = LiveRideSnapshot.decode(data),
              !CompanionRideState.isBacklog(snapshot, at: Date()) else { return }
        switch state.phase {
        case .idle, .ended:
            state.mirroringStarted(at: Date())
            startTicking()
        case .waiting, .live, .stale:
            break
        }
        #if DEBUG
        PhoneLog.companion.notice("watch message snapshot received")
        #endif
        state.receive(snapshot, at: Date())
    }

    // MARK: - Ask the watch to mirror (mirroring-recovery AC7a)

    /// Called when the app comes to the foreground: with no live ride on
    /// screen, ask the watch to mirror now. The watch ignores it with no ride.
    func requestMirroringIfNeeded() {
        if case .live = state.phase { return }
        CompanionMessageTransport.send(MirroringRequest(sentAt: Date()))
        #if DEBUG
        PhoneLog.companion.notice("mirroring requested from the watch")
        #endif
    }

    // MARK: - Debug feed (AC25)

    #if DEBUG
    /// Lets the demo feed drive the same state the mirrored session drives.
    func applyDemo(_ apply: (inout CompanionRideState) -> Void) {
        apply(&state)
    }

    private func scheduleDebugAutoStart() {
        guard let raw = UserDefaults.standard.string(forKey: "autoStartWatch"),
              let kind = PhoneWorkoutKind(rawValue: raw) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            PhoneLog.companion.notice("autoStartWatch: \(kind.rawValue, privacy: .public)")
            self?.startRide(kind)
        }
    }
    #endif
}

// MARK: - HKWorkoutSessionDelegate (called on a background queue)

extension CompanionSession: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended || toState == .stopped else { return }
        DispatchQueue.main.async { self.endRide() }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        #if DEBUG
        PhoneLog.companion.error("mirrored session failed: \(error.localizedDescription, privacy: .public)")
        #endif
        DispatchQueue.main.async { self.endRide() }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
        let snapshots = data.compactMap(LiveRideSnapshot.decode)
        #if DEBUG
        PhoneLog.companion.notice("received snapshots=\(snapshots.count, privacy: .public) of \(data.count, privacy: .public)")
        #endif
        DispatchQueue.main.async {
            // ride-zone-bars AC8: skip backlog and apply only the newest, so
            // returning from the background doesn't replay the queue.
            let now = Date()
            for snapshot in CompanionRideState.toApply(snapshots, at: now) {
                self.state.receive(snapshot, at: now)
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
        // Temporary disconnects show as "Waiting for watch…" via the stale timer.
        #if DEBUG
        PhoneLog.companion.notice("mirroring disconnected: \(error?.localizedDescription ?? "no error", privacy: .public)")
        #endif
    }
}
