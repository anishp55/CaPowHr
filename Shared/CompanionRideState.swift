//
//  CompanionRideState.swift
//  Shared between the watch app and the iOS companion.
//
//  What the iPhone shows for a mirrored ride (docs/specs/ios-companion.md,
//  AC4–AC7). Pure: the iOS app feeds it events and the current time.
//

import Foundation

struct CompanionRideState: Equatable {
    enum Phase: Equatable {
        case idle
        case waiting
        case live(LiveRideSnapshot)
        case stale(LiveRideSnapshot)
        /// The last snapshot received, if any.
        case ended(LiveRideSnapshot?)
    }

    /// With no snapshot for longer than this, `.live` becomes `.stale`.
    static let staleAfter: TimeInterval = 3

    private(set) var phase: Phase = .idle
    private(set) var lastReceivedAt: Date?

    mutating func mirroringStarted(at date: Date) {
        // STUB (red phase): implemented in plan task 4.
    }

    mutating func receive(_ snapshot: LiveRideSnapshot, at date: Date) {
        // STUB (red phase): implemented in plan task 4.
    }

    mutating func tick(now: Date) {
        // STUB (red phase): implemented in plan task 4.
    }

    /// The remote session ended or failed.
    mutating func sessionEnded() {
        // STUB (red phase): implemented in plan task 4.
    }

    /// True only while a ride is in progress (`.waiting`, `.live`, `.stale`).
    var keepsScreenAwake: Bool {
        // STUB (red phase): implemented in plan task 4.
        false
    }
}
