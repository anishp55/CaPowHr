//
//  ZoneBarModel.swift
//  Shared between the watch app and the iOS companion.
//
//  The blocks of a zone bar on the iPhone ride screen
//  (docs/specs/ride-zone-bars.md, AC2). Pure.
//

import Foundation

struct ZoneBarModel: Equatable {
    /// One colour per zone, zone 1 first.
    let colors: [ZoneColor]
    /// 0-based position of the current zone, or nil (all blocks dimmed).
    let currentIndex: Int?

    /// 7 blocks in the power palette.
    static func power(_ zone: ZoneReading?) -> ZoneBarModel {
        make(zone, palette: ZonePalette.power)
    }

    /// 5 blocks in Apple Fitness's heart-rate palette.
    static func heartRate(_ zone: ZoneReading?) -> ZoneBarModel {
        make(zone, palette: ZonePalette.heartRate)
    }

    private static func make(_ zone: ZoneReading?, palette: [ZoneColor]) -> ZoneBarModel {
        let current = zone.map { min(max($0.index, 1), palette.count) - 1 }
        return ZoneBarModel(colors: palette, currentIndex: current)
    }
}
