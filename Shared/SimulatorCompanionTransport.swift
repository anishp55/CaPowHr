//
//  SimulatorCompanionTransport.swift
//  Shared between the watch app and the iOS companion.
//
//  DEBUG + simulator only. Workout mirroring doesn't work between paired
//  simulators (a known Apple limitation), so the watch sends the same 1 Hz
//  `LiveRideSnapshot` data over WatchConnectivity messages instead, letting a
//  simulator ride exercise everything except the mirroring call itself
//  (docs/specs/ios-companion.md, AC33). Device builds never compile this.
//

#if DEBUG && targetEnvironment(simulator)
import Foundation
import WatchConnectivity
import os

enum SimulatorCompanionTransport {
    static let snapshotKey = "debugSnapshot"
    static let endedKey = "debugRideEnded"

    private static let log = Logger(subsystem: "capowhr", category: "companion")
    private static var loggedUnreachable = false

    /// Watch → phone: one encoded snapshot.
    static func send(snapshot: Data) {
        send([snapshotKey: snapshot], label: "snapshot")
    }

    /// Watch → phone: the ride has ended.
    static func sendEnded() {
        send([endedKey: true], label: "ended")
    }

    private static func send(_ message: [String: Any], label: String) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isReachable else {
            if !loggedUnreachable {
                loggedUnreachable = true
                log.notice("debug transport: phone not reachable")
            }
            return
        }
        loggedUnreachable = false
        session.sendMessage(message, replyHandler: nil) { error in
            log.error("debug transport send failed: \(error.localizedDescription, privacy: .public)")
        }
        log.notice("debug transport sent \(label, privacy: .public)")
    }
}
#endif
