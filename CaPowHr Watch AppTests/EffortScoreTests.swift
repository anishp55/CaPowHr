//
//  EffortScoreTests.swift
//  CaPowHr Watch AppTests
//
//  Acceptance tests for docs/specs/effort-score.md (pure types only).
//  AC4 and AC9 are wiring; AC10 is a device check.
//

import Testing
import Foundation
@testable import CaPowHr_Watch_App

struct EffortScoreTests {

    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func context(max: Double? = 189, rest: Double? = 63) -> EffortContext {
        EffortContext(maxHR: max, restingHR: rest, computedAt: t0)
    }

    // MARK: - AC1: formula

    @Test("AC1: 11 × HRR − 3, rounded to the nearest 0.5")
    func ac1_formulaAndRounding() {
        // rest 60, max 160: avg 130 → HRR 0.70 → 4.70 → 4.5; avg 131 → 0.71 → 4.81 → 5.0
        #expect(EffortScore.estimate(averageHR: 130, restingHR: 60, maxHR: 160) == 4.5)
        #expect(EffortScore.estimate(averageHR: 131, restingHR: 60, maxHR: 160) == 5.0)
        // avg 120 → HRR 0.60 → 3.6 → 3.5
        #expect(EffortScore.estimate(averageHR: 120, restingHR: 60, maxHR: 160) == 3.5)
    }

    @Test("AC1: clamped to 1–10")
    func ac1_clamped() {
        #expect(EffortScore.estimate(averageHR: 70, restingHR: 60, maxHR: 160) == 1)
        #expect(EffortScore.estimate(averageHR: 250, restingHR: 60, maxHR: 160) == 10)
    }

    @Test("AC1: nil for missing or unusable inputs")
    func ac1_nilInputs() {
        #expect(EffortScore.estimate(averageHR: nil, restingHR: 60, maxHR: 160) == nil)
        #expect(EffortScore.estimate(averageHR: 130, restingHR: nil, maxHR: 160) == nil)
        #expect(EffortScore.estimate(averageHR: 130, restingHR: 60, maxHR: nil) == nil)
        #expect(EffortScore.estimate(averageHR: 130, restingHR: 160, maxHR: 160) == nil)
        #expect(EffortScore.estimate(averageHR: 0, restingHR: 60, maxHR: 160) == nil)
        // Sanity: the same inputs with a usable max give a score.
        #expect(EffortScore.estimate(averageHR: 130, restingHR: 60, maxHR: 190) != nil)
    }

    // MARK: - AC2: FITIV spot checks

    @Test("AC2: FITIV's scores within ±0.5 at rest 63, max 189")
    func ac2_fitivSpotChecks() {
        let checks: [(averageHR: Double, fitiv: Double)] = [(109, 1), (122, 2), (140, 3.5), (154, 5), (168, 6.5)]
        for check in checks {
            let score = EffortScore.estimate(averageHR: check.averageHR, restingHR: 63, maxHR: 189)
            #expect(score != nil, "avg \(check.averageHR)")
            if let score {
                #expect(abs(score - check.fitiv) <= 0.5, "avg \(check.averageHR): \(score) vs FITIV \(check.fitiv)")
            }
        }
    }

    // MARK: - AC3: EffortContext

    @Test("AC3: EffortContext round-trips with v = 1, nils included, and rejects other data")
    func ac3_contextCodec() throws {
        let full = context()
        let decoded = try #require(EffortContext.decode(full.encoded()))
        #expect(decoded == full)
        #expect(decoded.v == 1)

        let empty = context(max: nil, rest: nil)
        #expect(EffortContext.decode(empty.encoded()) == empty)

        var future = full
        future.v = 2
        #expect(EffortContext.decode(future.encoded()) == nil)
        var other = full
        other.kind = "power"
        #expect(EffortContext.decode(other.encoded()) == nil)
        #expect(EffortContext.decode(Data("nope".utf8)) == nil)

        let power = PowerZoneContext(hasPreferredPowerZones: false, ftpWatts: 150, computedAt: t0)
        #expect(EffortContext.decode(power.encoded()) == nil)
    }

    // MARK: - AC5: which rides get a score

    @Test("AC5: bike rides and rows get a score from average HR and the context")
    func ac5_bikeAndRow() {
        #expect(EffortCalculation.calculated(for: .indoorCycle, averageHR: 154, context: context()) == 5)
        #expect(EffortCalculation.calculated(for: .indoorRow, averageHR: 154, context: context()) == 5)
    }

    @Test("AC5: no score for other types, no context or no HR")
    func ac5_noScore() {
        #expect(EffortCalculation.calculated(for: .indoorCycle, averageHR: 154, context: context()) != nil)
        #expect(EffortCalculation.calculated(for: .indoorRun, averageHR: 154, context: context()) == nil)
        #expect(EffortCalculation.calculated(for: .indoorWalk, averageHR: 154, context: context()) == nil)
        #expect(EffortCalculation.calculated(for: .indoorCycle, averageHR: 154, context: nil) == nil)
        #expect(EffortCalculation.calculated(for: .indoorCycle, averageHR: nil, context: context()) == nil)
        #expect(EffortCalculation.calculated(for: .indoorCycle, averageHR: 154, context: context(max: nil)) == nil)
    }

    // MARK: - AC6: the picker

    @Test("AC6: taps move 0.5 within 1–10; no value gives 5")
    func ac6_picker() {
        #expect(EffortScore.adjusted(nil, steps: 1) == 5)
        #expect(EffortScore.adjusted(nil, steps: -1) == 5)
        #expect(EffortScore.adjusted(4.5, steps: 1) == 5)
        #expect(EffortScore.adjusted(4.5, steps: -1) == 4)
        #expect(EffortScore.adjusted(10, steps: 1) == 10)
        #expect(EffortScore.adjusted(1, steps: -1) == 1)
    }

    // MARK: - AC7, AC8: what gets saved

    @Test("AC7: unchanged score saves one estimate")
    func ac7_unchanged() {
        #expect(EffortCalculation.samples(calculated: 4.5, chosen: 4.5) == [EffortSample(kind: .estimate, value: 4.5)])
    }

    @Test("AC7: a changed score saves the estimate and the owner's rating")
    func ac7_changed() {
        #expect(EffortCalculation.samples(calculated: 4.5, chosen: 3) == [
            EffortSample(kind: .estimate, value: 4.5),
            EffortSample(kind: .rating, value: 3)
        ])
    }

    @Test("AC7: with no calculated score, only a chosen value is saved, as a rating")
    func ac7_noCalculated() {
        #expect(EffortCalculation.samples(calculated: nil, chosen: 6) == [EffortSample(kind: .rating, value: 6)])
        #expect(EffortCalculation.samples(calculated: nil, chosen: nil).isEmpty)
    }

    @Test("AC8: auto-save saves the calculated value as an estimate")
    func ac8_autoSave() {
        // Auto-save passes chosen == calculated.
        #expect(EffortCalculation.samples(calculated: 6.5, chosen: 6.5) == [EffortSample(kind: .estimate, value: 6.5)])
    }
}
