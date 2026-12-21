//
//  MirroringRecoveryPolicy.swift
//  Shared between the watch app and the iOS companion.
//
//  When the watch should (re)try HealthKit workout mirroring, send snapshots
//  over the mirrored session, and fall back to WatchConnectivity
//  (docs/specs/mirroring-recovery.md, AC1–AC4, AC6, AC7a). Pure: the watch
//  feeds it events and the current time and runs the effects it returns.
//

import Foundation

struct MirroringRecoveryPolicy: Equatable {
    /// An attempt with no completion after this long counts as failed (AC2).
    static let attemptTimeout: TimeInterval = 5
    /// Wait after the 1st, 2nd, … failed attempt; the last value repeats (AC1).
    static let retryDelays: [TimeInterval] = [2, 4, 8, 16, 30]
    /// After a remote disconnect, one probe send this often (AC4).
    static let probeInterval: TimeInterval = 3
    /// Mirroring down this long during a ride switches on the fallback (AC6).
    static let fallbackAfter: TimeInterval = 10

    enum Effect: Equatable {
        /// Call `startMirroringToCompanionDevice`; report its completion with
        /// `attemptFinished(attempt:success:at:)` using this number.
        case startMirroring(attempt: Int)
    }

    /// True once an attempt or a send succeeded, until a disconnect.
    private(set) var isMirroring = false

    private var isWanted = false
    private var isRideActive = false
    private var attemptCount = 0
    private var inFlight: (attempt: Int, startedAt: Date)?
    private var failures = 0
    private var nextAttemptAt: Date?
    /// When mirroring last went (or started out) down during this ride.
    private var downSince: Date?
    /// Set after a disconnect or a phone request: sends act as probes.
    private var isProbing = false
    private var lastProbeAt: Date?
    /// The phone asked: fall back at once until mirroring is up.
    private var forcesFallback = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.isMirroring == rhs.isMirroring
            && lhs.isWanted == rhs.isWanted
            && lhs.isRideActive == rhs.isRideActive
            && lhs.attemptCount == rhs.attemptCount
            && lhs.inFlight?.attempt == rhs.inFlight?.attempt
            && lhs.inFlight?.startedAt == rhs.inFlight?.startedAt
            && lhs.failures == rhs.failures
            && lhs.nextAttemptAt == rhs.nextAttemptAt
            && lhs.downSince == rhs.downSince
            && lhs.isProbing == rhs.isProbing
            && lhs.lastProbeAt == rhs.lastProbeAt
            && lhs.forcesFallback == rhs.forcesFallback
    }

    /// Mirroring is wanted (the ride's start path asked for it). Idempotent.
    @discardableResult
    mutating func requestMirroring(at now: Date) -> [Effect] {
        isWanted = true
        return attemptIfDue(at: now)
    }

    /// The workout session reached `.running`.
    @discardableResult
    mutating func sessionRunning(at now: Date) -> [Effect] {
        if !isRideActive {
            isRideActive = true
            if !isMirroring && downSince == nil { downSince = now }
        }
        return attemptIfDue(at: now)
    }

    /// A `startMirroringToCompanionDevice` completion arrived.
    mutating func attemptFinished(attempt: Int, success: Bool, at now: Date) {
        guard isRideActive else { return }
        if success {
            markUp()
            return
        }
        // A late failure from an attempt that already timed out changes nothing.
        guard let current = inFlight, current.attempt == attempt else { return }
        fail(at: now)
    }

    /// Called every second during a ride: timeouts and due retries.
    @discardableResult
    mutating func tick(at now: Date) -> [Effect] {
        guard isRideActive else { return [] }
        if let current = inFlight, now.timeIntervalSince(current.startedAt) >= Self.attemptTimeout {
            fail(at: now)
        }
        return attemptIfDue(at: now)
    }

    /// `didDisconnectFromRemoteDeviceWithError` arrived.
    mutating func remoteDisconnected(at now: Date) {
        guard isRideActive else { return }
        goDown(at: now)
        nextAttemptAt = now.addingTimeInterval(Self.retryDelays[0])
    }

    /// Whether to send this tick's snapshot over the mirrored session: always
    /// while mirroring, one probe every `probeInterval` after a disconnect.
    mutating func snapshotSendDue(at now: Date) -> Bool {
        guard isRideActive else { return false }
        if isMirroring { return true }
        guard isProbing else { return false }
        if let last = lastProbeAt, now.timeIntervalSince(last) < Self.probeInterval { return false }
        lastProbeAt = now
        return true
    }

    /// A `sendToRemoteWorkoutSession` completion arrived.
    mutating func sendFinished(success: Bool, at now: Date) {
        guard isRideActive, success else { return }
        markUp()
    }

    /// Whether this tick's snapshot also goes over WatchConnectivity (AC6).
    func usesFallback(at now: Date) -> Bool {
        guard isRideActive, !isMirroring else { return false }
        if forcesFallback { return true }
        guard let downSince else { return false }
        return now.timeIntervalSince(downSince) >= Self.fallbackAfter
    }

    /// The phone asked for mirroring (`MirroringRequest`, AC7a).
    @discardableResult
    mutating func phoneRequested(at now: Date) -> [Effect] {
        guard isRideActive else { return [] }
        isWanted = true
        // The phone has no live ride, whatever the watch believes.
        goDown(at: now)
        forcesFallback = true
        nextAttemptAt = nil
        return attemptIfDue(at: now)
    }

    /// The ride ended or was discarded: back to the initial state.
    mutating func rideEnded() {
        self = MirroringRecoveryPolicy()
    }

    // MARK: - Private

    private mutating func attemptIfDue(at now: Date) -> [Effect] {
        guard isWanted, isRideActive, !isMirroring, inFlight == nil else { return [] }
        if let nextAttemptAt, now < nextAttemptAt { return [] }
        attemptCount += 1
        inFlight = (attemptCount, now)
        nextAttemptAt = nil
        return [.startMirroring(attempt: attemptCount)]
    }

    private mutating func fail(at now: Date) {
        inFlight = nil
        failures += 1
        let delay = Self.retryDelays[min(failures, Self.retryDelays.count) - 1]
        nextAttemptAt = now.addingTimeInterval(delay)
    }

    private mutating func markUp() {
        isMirroring = true
        inFlight = nil
        failures = 0
        nextAttemptAt = nil
        downSince = nil
        isProbing = false
        lastProbeAt = nil
        forcesFallback = false
    }

    private mutating func goDown(at now: Date) {
        if isMirroring || downSince == nil { downSince = now }
        isMirroring = false
        isProbing = true
        lastProbeAt = nil
        failures = 0
    }
}
