//
//  ZoneContextReceiver.swift
//  CaPowHr Watch App
//
//  Receives the power-zone context the iPhone sends with WatchConnectivity
//  application context and stores it (docs/specs/ios-companion.md, AC13).
//  The latest context wins; an unreadable one is ignored, not stored.
//

import Foundation
import WatchConnectivity
#if DEBUG
import os
#endif

final class ZoneContextReceiver: NSObject, WCSessionDelegate {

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

    private func store(_ applicationContext: [String: Any]) {
        guard let data = applicationContext[PowerZoneContext.applicationContextKey] as? Data,
              let context = PowerZoneContext.decode(data) else { return }
        AppSettings.powerZoneContext = context
        #if DEBUG
        CompanionDebugLog.zones.notice("zone context stored: preferred=\(context.hasPreferredPowerZones, privacy: .public) ftp=\(context.ftpWatts ?? -1, privacy: .public)")
        #endif
    }
}
