import Foundation

/// A span of booked energy, ready to write as one `activeEnergyBurned` sample.
struct EnergyInterval: Equatable {
    let start: Date
    let end: Date
    let kcal: Double
}

/// Integrates reported power (watts) into metabolic kcal for the saved workout.
/// See docs/specs/calorie-fix.md AC4–AC8.
///
/// RED-PHASE STUB: signatures only. Implemented in calorie-fix task 2.
struct PowerEnergyAccumulator {
    /// Joules of mechanical work per metabolic kcal (~24% gross efficiency).
    static let joulesPerKcal: Double = 1004.0
    /// Gaps between readings longer than this are a dropout and aren't booked.
    static let maxGap: TimeInterval = 5
    /// Pending energy is emitted as an interval once it spans at least this long.
    static let flushInterval: TimeInterval = 5

    private(set) var totalKcal: Double = 0

    mutating func record(watts: Double, at time: Date) -> EnergyInterval? { nil }
    mutating func flush(at time: Date) -> EnergyInterval? { nil }
    mutating func rebaseline() {}
    mutating func reset() {}
}
