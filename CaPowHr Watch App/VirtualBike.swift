import Foundation

/// Debug-only fake bike settings, read from launch arguments via UserDefaults
/// (e.g. `-virtualBikeWatts 150`). See docs/specs/calorie-fix.md AC18–AC19.
///
/// RED-PHASE STUB: signatures only. Implemented in calorie-fix task 6.
struct VirtualBikeConfig {
    let watts: Double
    let cadenceRpm: Double
    let speedMps: Double

    var isEnabled: Bool { false }

    init(defaults: UserDefaults = .standard) {
        watts = 0
        cadenceRpm = 0
        speedMps = 0
    }
}
