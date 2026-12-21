//
//  CompanionMessageTransport.swift
//  Shared between the watch app and the iOS companion.
//
//  WatchConnectivity messages between the apps on devices
//  (docs/specs/mirroring-recovery.md):
//  - watch → phone: the live snapshot and "ride ended" when mirroring is down
//    (the AC6 fallback);
//  - phone → watch: `MirroringRequest` when the phone has no live ride (AC7a).
//  The simulator stand-in (`SimulatorCompanionTransport`) stays separate.
//

import Foundation
import WatchConnectivity

enum CompanionMessageTransport {
    static let snapshotKey = "liveSnapshot"
    static let endedKey = "rideEnded"

    /// Watch → phone: one encoded snapshot. False if the phone isn't reachable.
    @discardableResult
    static func send(snapshot: Data) -> Bool {
        sendMessage([snapshotKey: snapshot])
    }

    /// Watch → phone: the ride has ended.
    @discardableResult
    static func sendEnded() -> Bool {
        sendMessage([endedKey: true])
    }

    /// Phone → watch: ask for mirroring now. Uses a message when the watch is
    /// reachable, otherwise queues it (the watch ignores stale requests).
    static func send(_ request: MirroringRequest) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated else { return }
        let payload: [String: Any] = [MirroringRequest.messageKey: request.encoded()]
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        } else {
            session.transferUserInfo(payload)
        }
    }

    private static func sendMessage(_ message: [String: Any]) -> Bool {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isReachable else {
            return false
        }
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        return true
    }
}
