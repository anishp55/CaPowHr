//
//  MirroringLog.swift
//  CaPowHr Watch App
//
//  The watch's own record of mirroring events (docs/specs/mirroring-recovery.md,
//  AC9, AC10). watchOS doesn't keep the app's os_log lines on the device, so
//  each event also goes into a `RideLogStore` saved in Application Support,
//  which Settings → Share Mirroring Log shares. Main thread only.
//

import Foundation
import os

enum MirroringLog {
    private static let logger = Logger(subsystem: "capowhr", category: "companion")
    private static var store: RideLogStore = load()
    private static var rideStartedAt: Date?

    /// Starts a new ride in the log.
    static func beginRide(at date: Date) {
        rideStartedAt = date
        store.beginRide(startedAt: date)
        save()
    }

    /// One event line: wall-clock time, seconds into the ride, the event.
    static func log(_ event: String) {
        let now = Date()
        let elapsed = rideStartedAt.map { String(format: "+%.1fs", now.timeIntervalSince($0)) } ?? "+?s"
        let line = "\(ISO8601DateFormatter().string(from: now)) \(elapsed) \(event)"
        logger.notice("\(line, privacy: .public)")
        store.append(line)
        save()
    }

    /// The last rides' events, oldest first.
    static var exportText: String {
        store.exportText.isEmpty ? "No mirroring events recorded yet." : store.exportText
    }

    // MARK: - Persistence

    private static var fileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("mirroring-log.json")
    }

    private static func load() -> RideLogStore {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url),
              let store = try? JSONDecoder().decode(RideLogStore.self, from: data) else {
            return RideLogStore()
        }
        return store
    }

    private static func save() {
        guard let url = fileURL, let data = try? JSONEncoder().encode(store) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
