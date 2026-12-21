//
//  MirroringRecoveryPolicy.swift
//  Shared between the watch app and the iOS companion.
//
//  When the watch should (re)try HealthKit workout mirroring, send snapshots
//  over the mirrored session, and fall back to WatchConnectivity
//  (docs/specs/mirroring-recovery.md, AC1–AC4, AC6, AC7a). Pure: the watch
//  feeds it events and the current time and runs the effects it returns.
//
//  RED-PHASE STUB: every method is a no-op so the tests fail.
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

    /// Mirroring is wanted (the ride's start path asked for it). Idempotent.
    @discardableResult
    mutating func requestMirroring(at now: Date) -> [Effect] { [] }

    /// The workout session reached `.running`.
    @discardableResult
    mutating func sessionRunning(at now: Date) -> [Effect] { [] }

    /// A `startMirroringToCompanionDevice` completion arrived.
    mutating func attemptFinished(attempt: Int, success: Bool, at now: Date) {}

    /// Called every second during a ride: timeouts and due retries.
    @discardableResult
    mutating func tick(at now: Date) -> [Effect] { [] }

    /// `didDisconnectFromRemoteDeviceWithError` arrived.
    mutating func remoteDisconnected(at now: Date) {}

    /// Whether to send this tick's snapshot over the mirrored session: always
    /// while mirroring, one probe every `probeInterval` after a disconnect.
    mutating func snapshotSendDue(at now: Date) -> Bool { false }

    /// A `sendToRemoteWorkoutSession` completion arrived.
    mutating func sendFinished(success: Bool, at now: Date) {}

    /// Whether this tick's snapshot also goes over WatchConnectivity (AC6).
    func usesFallback(at now: Date) -> Bool { false }

    /// The phone asked for mirroring (`MirroringRequest`, AC7a).
    @discardableResult
    mutating func phoneRequested(at now: Date) -> [Effect] { [] }

    /// The ride ended or was discarded: back to the initial state.
    mutating func rideEnded() {}
}
