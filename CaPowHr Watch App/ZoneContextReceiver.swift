//
//  ZoneContextReceiver.swift
//  CaPowHr Watch App
//
//  Receives the power-zone context the iPhone sends with WatchConnectivity
//  application context and stores it (docs/specs/ios-companion.md, AC13).
//  The latest context wins; an unreadable one is ignored, not stored.
//  Also receives the phone's `MirroringRequest` (mirroring-recovery AC7a);
//  it owns the watch's only WCSession delegate.
//

import Foundation
import WatchConnectivity
#if DEBUG
import os
#endif

final class ZoneContextReceiver: NSObject, WCSessionDelegate {

    /// Called on the main thread with each valid `MirroringRequest`.
    var onMirroringRequest: ((MirroringRequest) -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        // A context sent while the watch app wasn't running is delivered here.
        if activationState == .activated {
            store(session.receivedApplicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        store(applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleMirroringRequest(in: message)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handleMirroringRequest(in: userInfo)
    }

    private func handleMirroringRequest(in payload: [String: Any]) {
        guard let data = payload[MirroringRequest.messageKey] as? Data,
              let request = MirroringRequest.decode(data) else { return }
        DispatchQueue.main.async { self.onMirroringRequest?(request) }
    }

    private func store(_ applicationContext: [String: Any]) {
        // effort-score AC4: travels in the same dictionary as the zone context.
        if let data = applicationContext[EffortContext.applicationContextKey] as? Data,
           let effort = EffortContext.decode(data) {
            AppSettings.effortContext = effort
        }
        guard let data = applicationContext[PowerZoneContext.applicationContextKey] as? Data,
              let context = PowerZoneContext.decode(data) else { return }
        AppSettings.powerZoneContext = context
        #if DEBUG
        CompanionDebugLog.zones.notice("zone context stored: preferred=\(context.hasPreferredPowerZones, privacy: .public) ftp=\(context.ftpWatts ?? -1, privacy: .public)")
        #endif
    }
}
