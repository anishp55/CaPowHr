import Foundation

/// Fake bike settings for testing in the simulator, which has no Bluetooth.
/// Read from `UserDefaults`, so launch arguments work, e.g.
/// `-virtualBikeWatts 150 -virtualBikeCadence 90 -virtualBikeSpeedMps 8.5`.
/// Only DEBUG builds ever act on it (`WorkoutManager`'s virtual bike driver).
/// See docs/specs/calorie-fix.md AC18–AC19.
struct VirtualBikeConfig {
    static let wattsKey = "virtualBikeWatts"
    static let cadenceKey = "virtualBikeCadence"
    static let speedKey = "virtualBikeSpeedMps"

    static let defaultCadenceRpm: Double = 85
    static let defaultSpeedMps: Double = 8

    let watts: Double
    let cadenceRpm: Double
    let speedMps: Double

    /// Off unless a positive wattage is configured.
    var isEnabled: Bool { watts > 0 }

    init(defaults: UserDefaults = .standard) {
        watts = defaults.double(forKey: Self.wattsKey)
        cadenceRpm = defaults.object(forKey: Self.cadenceKey) == nil
            ? Self.defaultCadenceRpm
            : defaults.double(forKey: Self.cadenceKey)
        speedMps = defaults.object(forKey: Self.speedKey) == nil
            ? Self.defaultSpeedMps
            : defaults.double(forKey: Self.speedKey)
    }
}
