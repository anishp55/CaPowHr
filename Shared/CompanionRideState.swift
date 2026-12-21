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
    /// When the last *applied* snapshot arrived (ignored ones don't count).
    private(set) var lastReceivedAt: Date?
    private var lastAppliedSentAt: Date?
    /// Chart history for the ride screen (AC35): only applied snapshots.
    private(set) var history = RideHistory()

    /// A new mirrored session: forget any previous ride.
    mutating func mirroringStarted(at date: Date) {
        phase = .waiting
        lastReceivedAt = nil
        lastAppliedSentAt = nil
        history = RideHistory()
    }

    /// A mirrored session arrived (docs/specs/mirroring-recovery.md, AC7).
    /// Mid-ride (`.waiting`, `.live`, `.stale`) it replaces the old one and
    /// keeps the ride; from `.idle` or `.ended` it starts a new ride.
    mutating func mirroredSessionArrived(at date: Date) {
        switch phase {
        case .waiting, .live, .stale: return
        case .idle, .ended: mirroringStarted(at: date)
        }
    }

    /// Applies a snapshot unless it isn't newer than the last applied one
    /// (AC7) or the ride has already ended.
    /// Arrival older than this is backlog from the background (ride-zone-bars AC8).
    static let backlogAge: TimeInterval = 3

    /// True if the snapshot was sent more than `backlogAge` before `date`.
    static func isBacklog(_ snapshot: LiveRideSnapshot, at date: Date) -> Bool {
        date.timeIntervalSince(snapshot.sentAt) > backlogAge
    }

    /// From one delivery, the snapshots to apply: only the newest that isn't
    /// backlog, so the screen jumps to now instead of replaying (AC8).
    static func toApply(_ batch: [LiveRideSnapshot], at date: Date) -> [LiveRideSnapshot] {
        guard let newest = batch.filter({ !isBacklog($0, at: date) }).max(by: { $0.sentAt < $1.sentAt }) else {
            return []
        }
        return [newest]
    }

    mutating func receive(_ snapshot: LiveRideSnapshot, at date: Date) {
        if case .ended = phase { return }
        if let last = lastAppliedSentAt, snapshot.sentAt <= last { return }
        lastAppliedSentAt = snapshot.sentAt
        lastReceivedAt = date
        phase = .live(snapshot)
        history.append(snapshot)
    }

    mutating func tick(now: Date) {
        guard case .live(let snapshot) = phase, let lastReceivedAt else { return }
        if now.timeIntervalSince(lastReceivedAt) > Self.staleAfter {
            phase = .stale(snapshot)
        }
    }

    /// The remote session ended or failed.
    mutating func sessionEnded() {
        phase = .ended(lastSnapshot)
    }

    /// True only while a ride is in progress (`.waiting`, `.live`, `.stale`).
    var keepsScreenAwake: Bool {
        switch phase {
        case .waiting, .live, .stale: return true
        case .idle, .ended: return false
        }
    }

    /// The most recent snapshot shown, if any.
    var lastSnapshot: LiveRideSnapshot? {
        switch phase {
        case .live(let snapshot), .stale(let snapshot): return snapshot
        case .ended(let snapshot): return snapshot
        case .idle, .waiting: return nil
        }
    }
}
