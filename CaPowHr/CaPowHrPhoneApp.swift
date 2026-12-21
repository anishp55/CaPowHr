//
//  CaPowHrPhoneApp.swift
//  CaPowHr (iOS companion)
//
//  Entry point. The app delegate owns the companion session so the mirroring
//  handler is set at launch, even when the system launches the app in the
//  background for a mirrored ride (docs/specs/ios-companion.md, AC21).
//

import SwiftUI
import UIKit

final class PhoneAppDelegate: NSObject, UIApplicationDelegate {
    let session = CompanionSession()
    private(set) lazy var zonePublisher = ZoneContextPublisher(healthStore: session.healthStore)

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        session.activate()
        session.onRideEnded = { [weak self] in self?.zonePublisher.publish() }
        zonePublisher.onContextSent = { [weak self] context in
            self?.session.ftpWatts = context.ftpWatts
        }
        zonePublisher.onWatchMessage = { [weak self] message in
            DispatchQueue.main.async { self?.session.receiveWatchMessage(message) }
        }
        zonePublisher.activate()
        return true
    }
}

@main
struct CaPowHrPhoneApp: App {
    @UIApplicationDelegateAdaptor(PhoneAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            PhoneRootView(session: appDelegate.session, zonePublisher: appDelegate.zonePublisher)
        }
    }
}
