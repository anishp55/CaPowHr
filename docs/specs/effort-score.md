# Effort score

**Status:** approved (owner, 2026-12-21: CaPowHr now, FITIV's algorithm, half points, max HR over 12 months)
**Spec file:** `docs/specs/effort-score.md`  ·  **Tests:** `CaPowHr Watch AppTests/EffortScoreTests.swift`

## Problem / goal
Effort on bike and rowing workouts is entered by hand in Fitness after every ride. FITIV fills it in for the workouts it records with a straight line in average heart rate (project doc `effort-score-findings.md`: r = 0.96 over FITIV's 28 scores). CaPowHr works out the same score, shows it on the summary screen so it can be changed, and saves it with the workout, the way FITIV does.

## Acceptance criteria
**Formula** (pure, `Shared/EffortScore.swift`)

1. AC1: `EffortScore.estimate(averageHR:restingHR:maxHR:)` = `11 × HRR − 3`, `HRR = (avg − rest) / (max − rest)`, rounded to the nearest 0.5 and clamped to 1–10. Nil if any input is missing, max ≤ rest, or avg ≤ 0.
2. AC2: With resting 63 and max 189, FITIV's spot checks hold within ±0.5: 109→1, 122→2, 140→3.5, 154→5, 168→6.5.

**Inputs** (phone → watch)

3. AC3: `EffortContext` (`v: 1`, `kind: "effort"`, `maxHR`, `restingHR`, `computedAt`) round-trips; another version or kind decodes to nil; a `PowerZoneContext` doesn't decode as one. Missing values travel as nil.
4. AC4: The phone reads max HR (highest `heartRate` sample over the last 12 months) and the latest `restingHeartRate` from the last 2 days, and sends `effortContext` in the **same** application-context dictionary as `powerZoneContext` (a second `updateApplicationContext` would replace the first). It asks for read access to `heartRate` and `restingHeartRate` with its other permissions. The watch stores the context (`AppSettings.effortContext`).

**Watch**

5. AC5: When a bike ride or a row stops, the watch works out the score from the ride's average HR and the stored `EffortContext`. Other workout types, no context, or no HR give no score.
6. AC6: The summary screen shows **Effort** with − and + buttons (the Digital Crown scrolls the summary). Each tap moves 0.5 within 1–10; with no value it shows "–" and the first tap gives 5.
7. AC7: **Save Workout** saves the calculated value as an estimate (`estimatedWorkoutEffortScore`), as FITIV does. If the owner changed it, the changed value is also saved as his rating (`workoutEffortScore`). No value saves nothing; Discard saves nothing.
8. AC8: Auto-save saves the calculated value as an estimate, unchanged.
9. AC9: Each effort sample is zero-length at the workout's start and is related to the saved workout with `relateWorkoutEffortSample(_:with:activity:)` after `finishWorkout`. The watch asks for share access to both effort types. A failed effort save is logged and the workout save still counts.
10. AC10: (manual) On device, a ride shows the effort in Fitness, and changing it in Fitness still works. Note which value Fitness shows when Apple's own estimate is also saved.

## Out of scope
- Fitting the owner's own ratings instead of FITIV's formula.
- Effort on the phone's screens.
- Activity types other than bike and rower.

## Design
- **Affected files:** `Shared/EffortScore.swift`, `Shared/EffortContext.swift` (new); `CaPowHr Watch App/EffortCalculation.swift` (new, watch-only: workout types, save decision); `CaPowHr/ZoneContextPublisher.swift`, `CaPowHr/CompanionSession.swift` (reads, permissions, send); `CaPowHr Watch App/ZoneContextReceiver.swift`, `AppSettings.swift` (store); `WorkoutSummaryView.swift`, `ContentView.swift` (Effort row); `WorkoutManager.swift` (score at stop, save); `HealthKitManager.swift` (share types, relate).
- **Data / model changes:** UserDefaults `effortContext` (JSON `EffortContext` v1). Application-context key `effortContext`. HealthKit: watch share `workoutEffortScore`, `estimatedWorkoutEffortScore` (unit `appleEffortScore`); phone read `heartRate`, `restingHeartRate`.
- **Edge cases:** HR source Equipment or Apple Watch (whatever average the tracker has); paused time; display-only mode (no save, no effort); old context (still used).
- **Unverified:** whether `relateWorkoutEffortSample` saves a sample that wasn't saved first (it's the only path that worked for ratings before); whether share access asked on the watch is granted from the phone's sheet. Both are checked on the device (AC10).
- **Risk paths touched:** HealthKit writes and permissions (`HealthKitManager.swift`), persistence (`AppSettings.swift`).

## Plan
- [ ] 1. Failing tests for AC1–AC3, AC5–AC8 (pure) with stubs; red run on Codex; owner locks them
- [x] 2. Pure types: `EffortScore`, `EffortContext`, `EffortCalculation`
- [x] 3. Phone reads and send; watch store
- [x] 4. Watch summary Effort row and save path
- [ ] 5. Device ride for AC10; evidence in `docs/diag/`
- [ ] 6. Update ARCHITECTURE.md (done), decisions.md

## Deviations
- AC2: the 28 FITIV workouts aren't fixtures (their HR values are only in Health, which this work didn't read); the five spot checks from `effort-score-findings.md` stand in.
- AC6: − and + buttons instead of the Digital Crown, because the crown scrolls the summary.
- Red-phase tests and stubs are pushed red; the implementation was written before the lock so Codex could run red and green overnight (owner's request, 2026-12-21). The owner checks the test file is unchanged since the red commit before locking.
- Branched from `feature/mirroring-recovery` (both change `WorkoutManager` and `HealthKitManager`).
