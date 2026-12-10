//
//  ZonePalette.swift
//  Shared between the watch app and the iOS companion.
//
//  Zone colours (docs/specs/ios-companion.md, AC34). Heart rate and power
//  have separate scales, each picked only by its own zone index. Views map
//  `ZoneColor` to real colours.
//

import Foundation

enum ZoneColor: String, Equatable, CaseIterable {
    case gray, blue, cyan, lime, green, yellow, orange, red, pink, purple
}

enum ZonePalette {
    /// Matches Apple Fitness's five heart-rate zones.
    static let heartRate: [ZoneColor] = [.blue, .cyan, .lime, .orange, .pink]
    /// Seven cycling power zones.
    static let power: [ZoneColor] = [.gray, .blue, .green, .yellow, .orange, .red, .purple]

    /// nil → gray; an index outside 1...5 clamps to the nearest end.
    static func heartRateColor(_ zone: ZoneReading?) -> ZoneColor {
        // STUB (red phase): implemented after the tests are locked.
        .gray
    }

    /// nil → gray; an index outside 1...7 clamps to the nearest end.
    static func powerColor(_ zone: ZoneReading?) -> ZoneColor {
        // STUB (red phase): implemented after the tests are locked.
        .gray
    }
}
