//
//  ZoneBarModel.swift
//  Shared between the watch app and the iOS companion.
//
//  The blocks of a zone bar on the iPhone ride screen
//  (docs/specs/ride-zone-bars.md, AC2). Pure.
//
//  RED-PHASE STUB: no blocks.
//

import Foundation

struct ZoneBarModel: Equatable {
    /// One colour per zone, zone 1 first.
    let colors: [ZoneColor]
    /// 0-based position of the current zone, or nil (all blocks dimmed).
    let currentIndex: Int?

    /// 7 blocks in the power palette.
    static func power(_ zone: ZoneReading?) -> ZoneBarModel {
        ZoneBarModel(colors: [], currentIndex: nil)
    }

    /// 5 blocks in Apple Fitness's heart-rate palette.
    static func heartRate(_ zone: ZoneReading?) -> ZoneBarModel {
        ZoneBarModel(colors: [], currentIndex: nil)
    }
}
