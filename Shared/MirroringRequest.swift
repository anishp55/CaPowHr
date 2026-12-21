//
//  MirroringRequest.swift
//  Shared between the watch app and the iOS companion.
//
//  Phone → watch WatchConnectivity message: "I have no live ride, mirror
//  now" (docs/specs/mirroring-recovery.md, AC7a). Versioned like
//  LiveRideSnapshot; must never decode as a snapshot or the other way round.
//

import Foundation

struct MirroringRequest: Codable, Equatable {
    static let currentVersion = 1
    /// Key in the WatchConnectivity message dictionary.
    static let messageKey = "mirroringRequest"

    var v: Int = MirroringRequest.currentVersion
    /// Always "requestMirroring"; tells this message apart from others.
    var kind: String = "requestMirroring"
    var sentAt: Date

    func encoded() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    /// Nil for malformed data, another `kind`, or any version other than 1.
    static func decode(_ data: Data) -> MirroringRequest? {
        guard let request = try? JSONDecoder().decode(MirroringRequest.self, from: data),
              request.v == currentVersion,
              request.kind == "requestMirroring" else { return nil }
        return request
    }
}
