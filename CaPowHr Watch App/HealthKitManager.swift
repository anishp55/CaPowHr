import Foundation
import HealthKit
#if DEBUG
import os
#endif

protocol HealthKitManagerDelegate: AnyObject {
    func hkDidUpdateHeartRate(_ bpm: Double)
    /// Running total of the active energy Apple's data source has collected into
    /// the builder, in kcal. Only fires while `activeEnergyBurned` collection is
    /// still enabled.
    func hkDidUpdateActiveEnergy(_ kcal: Double)
    /// The workout session failed or ended without the app asking it to.
    func hkWorkoutSessionDidFail(_ message: String)
    /// The live zone changed (watchOS 27+). `reading.index` is 1-based.
    func hkDidUpdateZone(_ reading: ZoneReading, kind: WorkoutZoneKind)
    /// The mirrored session on the iPhone disconnected (mirroring-recovery AC4).
    func hkRemoteDeviceDidDisconnect(_ message: String?)
}

/// Which measurement a live zone update is for (ios-companion AC15).
enum WorkoutZoneKind {
    case heartRate
    case cyclingPower
}

#if DEBUG
/// DEBUG logs for the iPhone companion (ios-companion AC14, AC17, AC18).
enum CompanionDebugLog {
    static let companion = Logger(subsystem: "capowhr", category: "companion")
    static let zones = Logger(subsystem: "capowhr", category: "zones")
}
#endif

final class HealthKitManager: NSObject {
    weak var delegate: HealthKitManagerDelegate?

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKWorkoutBuilder?
    /// Retained so `activeEnergyBurned` collection can be turned off mid-session
    /// if the machine turns out to report its own energy.
    private var liveDataSource: HKLiveWorkoutDataSource?
    private var heartRateQuery: HKAnchoredObjectQuery?
    /// True once the session is mirrored to the iPhone (ios-companion AC17).

    // MARK: - Write throttling (avoid spamming HealthKit at BLE notification rate)
    private var lastPowerWriteAt: Date?
    private var lastCadenceWriteAt: Date?
    private var lastHeartRateWriteAt: Date?
    private var lastSpeedWriteAt: Date?
    private let minWriteInterval: TimeInterval = 1.0

    // MARK: - Authorization
    /// Quantity types CaPowHr asks to write, besides the workout itself (cycling-speed AC4).
    static let writeQuantityTypeIdentifiers: [HKQuantityTypeIdentifier] = [
        .heartRate,
        .cyclingPower,
        .cyclingCadence,
        .activeEnergyBurned,
        .distanceCycling,
        .distanceWalkingRunning,
        .runningSpeed,
        .walkingSpeed,
        .cyclingSpeed,
        .workoutEffortScore,
        .estimatedWorkoutEffortScore
    ]

    /// The Health quantity type for a speed sample (cycling-speed AC3, AC5).
    static func speedTypeIdentifier(for kind: SpeedSampleKind) -> HKQuantityTypeIdentifier {
        switch kind {
        case .cycling: return .cyclingSpeed
        case .running: return .runningSpeed
        case .walking: return .walkingSpeed
        }
    }

    func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else {
            print("HealthKit is not available on this device")
            return
        }

        // Energy read access matches Apple's workout sample code: the live data
        // source's active and basal energy estimates may not be collected without it
        // (calorie-fix AC24).
        // Cycling power read access is needed for live power-zone updates
        // (ios-companion AC16).
        let typesToRead: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .basalEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .cyclingPower)!
        ]

        var typesToWrite: Set<HKSampleType> = [HKObjectType.workoutType()]
        for identifier in Self.writeQuantityTypeIdentifiers {
            typesToWrite.insert(HKQuantityType(identifier))
        }

        healthStore.requestAuthorization(toShare: typesToWrite, read: typesToRead) { success, error in
            if let error = error {
                print("HealthKit authorization error: \(error.localizedDescription)")
            } else if success {
                print("HealthKit authorization granted")
            }
        }
    }

    // MARK: - Workout Configuration
    func configuration(for workoutType: WorkoutType) -> HKWorkoutConfiguration {
        let config = HKWorkoutConfiguration()
        config.locationType = .indoor
        
        switch workoutType {
        case .indoorCycle:
            config.activityType = .cycling
        case .indoorRun:
            config.activityType = .running
        case .indoorWalk:
            config.activityType = .walking
        case .indoorRow:
            config.activityType = .rowing
        }
        
        return config
    }

    // MARK: - Authorization Status Helpers
    func isWorkoutSharingAuthorized() -> Bool {
        return healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
    }

    // MARK: - Workout lifecycle
    /// `customPowerZoneBoundaries`: watts for custom cycling power zones, set
    /// before collection begins on watchOS 27+ (ios-companion AC14); nil = none.
    func beginWorkout(configuration: HKWorkoutConfiguration = {
        let c = HKWorkoutConfiguration()
        c.activityType = .cycling
        c.locationType = .indoor
        return c
    }(), customPowerZoneBoundaries: [Double]? = nil, completion: @escaping (Bool, Error?) -> Void) {
        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            self.workoutSession = session
            self.workoutBuilder = builder
            // Assign a live data source to ensure metrics stream correctly on all watchOS versions
            let dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
            // CaPowHr writes its own heart-rate and distance samples (equipment data,
            // honoring the user's HR-source preference). Disable automatic collection of
            // those types so the watch's own estimates don't sum with ours in the workout
            // totals (double-counted distance, duplicated HR).
            //
            // activeEnergyBurned is deliberately NOT in this list: Apple's estimate is
            // heart-rate informed and is what the Move ring shows live, so it owns energy
            // by default. Only a machine that demonstrably measures its own energy takes
            // over, via stopCollectingActiveEnergy().
            let selfWrittenTypes: [HKQuantityTypeIdentifier] = [
                .heartRate, .distanceCycling, .distanceWalkingRunning
            ]
            for identifier in selfWrittenTypes {
                if let type = HKQuantityType.quantityType(forIdentifier: identifier) {
                    dataSource.disableCollection(for: type)
                }
            }
            self.liveDataSource = dataSource
            builder.dataSource = dataSource
            builder.delegate = self
            session.delegate = self
            session.startActivity(with: Date())
            let beginCollection = {
                builder.beginCollection(withStart: Date()) { success, error in
                    completion(success, error)
                }
            }
            if let boundaries = customPowerZoneBoundaries {
                if #available(watchOS 27.0, *) {
                    // Custom zones must be set before collection begins.
                    Task {
                        await Self.applyCustomPowerZones(boundaries, to: builder)
                        beginCollection()
                    }
                    return
                }
            }
            beginCollection()
        } catch {
            completion(false, error)
        }
    }

    @available(watchOS 27.0, *)
    private static func applyCustomPowerZones(_ boundaries: [Double], to builder: HKLiveWorkoutBuilder) async {
        let powerType = HKQuantityType(.cyclingPower)
        let quantities = boundaries.map { HKQuantity(unit: .watt(), doubleValue: $0) }
        do {
            let configuration = try HKWorkoutZoneConfiguration(quantityType: powerType, zoneBoundaries: quantities)
            try await builder.setCustomZoneConfiguration(configuration, for: powerType)
            #if DEBUG
            CompanionDebugLog.zones.notice("custom power zones set: \(boundaries.map { Int($0) }, privacy: .public)")
            #endif
        } catch {
            // The ride still records; it just has no custom power zones.
            #if DEBUG
            CompanionDebugLog.zones.error("custom power zones failed: \(error.localizedDescription, privacy: .public)")
            #endif
        }
    }

    // MARK: - Mirroring to the iPhone (ios-companion AC17, AC18; mirroring-recovery)

    /// The session is running or paused, so mirroring can be attempted.
    var isSessionActive: Bool {
        guard let state = workoutSession?.state else { return false }
        return state == .running || state == .paused
    }

    /// One `startMirroringToCompanionDevice` attempt. `MirroringRecoveryPolicy`
    /// decides when; the completion may never come (mirroring-recovery AC2).
    func startMirroring(attempt: Int, completion: @escaping (Int, Bool, Error?) -> Void) {
        guard let session = workoutSession else {
            completion(attempt, false, nil)
            return
        }
        session.startMirroringToCompanionDevice { success, error in
            completion(attempt, success, error)
        }
    }

    /// Sends data to the mirrored session on the iPhone. Errors never affect
    /// recording; the caller reports the result to the policy.
    func sendToCompanion(_ data: Data, completion: @escaping (Bool, Error?) -> Void) {
        guard let session = workoutSession else {
            completion(false, nil)
            return
        }
        session.sendToRemoteWorkoutSession(data: data) { success, error in
            completion(success, error)
        }
    }

    /// Hand ownership of `activeEnergyBurned` to the caller, which will write the
    /// machine's own energy from here on. Energy Apple already collected stays in
    /// the builder; the caller must not re-book that interval.
    func stopCollectingActiveEnergy() {
        guard let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else { return }
        liveDataSource?.disableCollection(for: type)
    }

    func endWorkoutCollection(completion: @escaping (Bool, Error?) -> Void) {
        workoutSession?.end()
        workoutBuilder?.endCollection(withEnd: Date()) { success, error in
            completion(success, error)
        }
    }

    func pauseWorkout(at date: Date = Date()) {
        workoutSession?.pause()
    }

    func resumeWorkout(at date: Date = Date()) {
        workoutSession?.resume()
    }

    /// Ends the builder and saves the workout, then relates any effort
    /// samples to it (effort-score AC9). A failed effort save is logged only.
    func finishWorkout(effortSamples: [EffortSample] = [], completion: @escaping (Bool, Error?) -> Void) {
        workoutBuilder?.finishWorkout { workout, error in
            if let workout, !effortSamples.isEmpty {
                self.relateEffort(effortSamples, to: workout)
            }
            #if DEBUG
            let savedKcal = workout?.statistics(for: HKQuantityType(.activeEnergyBurned))?
                .sumQuantity()?.doubleValue(for: .kilocalorie())
            EnergyDebugLog.logger.notice("finishWorkout: saved=\(workout != nil, privacy: .public) activeEnergyKcal=\(savedKcal ?? -1, privacy: .public)")
            #endif
            if let error = error {
                print("Error finishing workout: \(error.localizedDescription)")
                completion(false, error)
            } else {
                completion(true, nil)
            }
            self.workoutBuilder = nil
            self.workoutSession = nil
            self.liveDataSource = nil
        }
    }

    /// Zero-length effort samples at the workout's start, related to it with
    /// `relateWorkoutEffortSample` (effort-score AC7, AC9).
    private func relateEffort(_ samples: [EffortSample], to workout: HKWorkout) {
        for effort in samples {
            let identifier: HKQuantityTypeIdentifier = effort.kind == .estimate ? .estimatedWorkoutEffortScore : .workoutEffortScore
            let sample = HKQuantitySample(
                type: HKQuantityType(identifier),
                quantity: HKQuantity(unit: .appleEffortScore(), doubleValue: effort.value),
                start: workout.startDate,
                end: workout.startDate
            )
            healthStore.relateWorkoutEffortSample(sample, with: workout, activity: nil) { success, error in
                if !success {
                    print("Error saving effort \(effort.value): \(error?.localizedDescription ?? "unknown")")
                }
                #if DEBUG
                EnergyDebugLog.logger.notice("effort \(effort.kind == .estimate ? "estimate" : "rating", privacy: .public) \(effort.value, privacy: .public): saved=\(success, privacy: .public)")
                #endif
            }
        }
    }

    func discardWorkout() {
        workoutBuilder?.discardWorkout()
        workoutBuilder = nil
        workoutSession = nil
        liveDataSource = nil
    }

    // MARK: - Heart Rate
    func startHeartRateQuery() {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }
        let predicate = HKQuery.predicateForSamples(withStart: Date(), end: nil, options: .strictStartDate)

        heartRateQuery = HKAnchoredObjectQuery(
            type: heartRateType,
            predicate: predicate,
            anchor: nil,
            limit: HKObjectQueryNoLimit
        ) { [weak self] _, samples, _, _, error in
            guard error == nil, let samples = samples as? [HKQuantitySample], let latest = samples.last else { return }
            let bpm = latest.quantity.doubleValue(for: HKUnit(from: "count/min"))
            DispatchQueue.main.async { self?.delegate?.hkDidUpdateHeartRate(bpm) }
        }

        heartRateQuery?.updateHandler = { [weak self] _, samples, _, _, error in
            guard error == nil, let samples = samples as? [HKQuantitySample], let latest = samples.last else { return }
            let bpm = latest.quantity.doubleValue(for: HKUnit(from: "count/min"))
            DispatchQueue.main.async { self?.delegate?.hkDidUpdateHeartRate(bpm) }
        }

        if let query = heartRateQuery { healthStore.execute(query) }
    }

    func stopHeartRateQuery() {
        if let query = heartRateQuery { healthStore.stop(query) }
        heartRateQuery = nil
    }

    // MARK: - Sample writes
    func addPowerSample(_ power: Double) {
        let now = Date()
        if let last = lastPowerWriteAt, now.timeIntervalSince(last) < minWriteInterval { return }
        lastPowerWriteAt = now
        guard let type = HKQuantityType.quantityType(forIdentifier: .cyclingPower) else { return }
        let quantity = HKQuantity(unit: HKUnit.watt(), doubleValue: power)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: now, end: now)
        workoutBuilder?.add([sample]) { success, error in
            if let error = error { print("Error adding power sample: \(error.localizedDescription)") }
        }
    }

    func addCadenceSample(_ cadenceRpm: Double) {
        let now = Date()
        if let last = lastCadenceWriteAt, now.timeIntervalSince(last) < minWriteInterval { return }
        lastCadenceWriteAt = now
        guard let type = HKQuantityType.quantityType(forIdentifier: .cyclingCadence) else { return }
        let quantity = HKQuantity(unit: HKUnit.count().unitDivided(by: HKUnit.minute()), doubleValue: cadenceRpm)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: now, end: now)
        workoutBuilder?.add([sample]) { _, error in
            if let error = error { print("Error adding cadence sample: \(error.localizedDescription)") }
        }
    }

    func addDistanceSample(_ distanceMetersDelta: Double, start: Date, end: Date) {
        guard let type = HKQuantityType.quantityType(forIdentifier: .distanceCycling) else { return }
        let quantity = HKQuantity(unit: HKUnit.meter(), doubleValue: distanceMetersDelta)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: start, end: end)
        workoutBuilder?.add([sample]) { _, error in
            if let error = error { print("Error adding distance sample: \(error.localizedDescription)") }
        }
    }

    func addWalkingRunningDistanceSample(_ distanceMetersDelta: Double, start: Date, end: Date) {
        guard let type = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) else { return }
        let quantity = HKQuantity(unit: HKUnit.meter(), doubleValue: distanceMetersDelta)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: start, end: end)
        workoutBuilder?.add([sample]) { _, error in
            if let error = error { print("Error adding walking/running distance sample: \(error.localizedDescription)") }
        }
    }

    /// `completion` runs once the sample has been handed to the builder (or at once
    /// if there's no builder), so callers can order it before `endWorkoutCollection`.
    func addEnergyBurnedSample(_ kiloCalories: Double, start: Date, end: Date, completion: (() -> Void)? = nil) {
        guard let builder = workoutBuilder,
              let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            completion?()
            return
        }
        let quantity = HKQuantity(unit: HKUnit.kilocalorie(), doubleValue: kiloCalories)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: start, end: end)
        builder.add([sample]) { _, error in
            if let error = error { print("Error adding energy sample: \(error.localizedDescription)") }
            completion?()
        }
    }

    func addHeartRateSample(_ bpm: Double) {
        let now = Date()
        if let last = lastHeartRateWriteAt, now.timeIntervalSince(last) < minWriteInterval { return }
        lastHeartRateWriteAt = now
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }
        let quantity = HKQuantity(unit: HKUnit(from: "count/min"), doubleValue: bpm)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: now, end: now)
        workoutBuilder?.add([sample]) { _, error in
            if let error = error { print("Error adding heart rate sample: \(error.localizedDescription)") }
        }
    }

    func addSpeedSample(_ metersPerSecond: Double, kind: SpeedSampleKind) {
        let now = Date()
        if let last = lastSpeedWriteAt, now.timeIntervalSince(last) < minWriteInterval { return }
        lastSpeedWriteAt = now
        let identifier = Self.speedTypeIdentifier(for: kind)
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return }
        let quantity = HKQuantity(unit: HKUnit.meter().unitDivided(by: HKUnit.second()), doubleValue: metersPerSecond)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: now, end: now)
        workoutBuilder?.add([sample]) { _, error in
            if let error = error { print("Error adding speed sample: \(error.localizedDescription)") }
        }
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate
extension HealthKitManager: HKLiveWorkoutBuilderDelegate {
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
              collectedTypes.contains(energyType),
              let sum = workoutBuilder.statistics(for: energyType)?.sumQuantity()
        else { return }

        let kcal = sum.doubleValue(for: HKUnit.kilocalorie())
        DispatchQueue.main.async { self.delegate?.hkDidUpdateActiveEnergy(kcal) }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        // Pause/resume/lap markers are driven from WorkoutManager; nothing to do here.
    }

    /// Live zone changes (ios-companion AC15). HealthKit's zone index is
    /// zero-based; `ZoneReading` is 1-based.
    @available(watchOS 27.0, *)
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didUpdateWorkoutZone zoneUpdate: HKLiveWorkoutZoneUpdate) {
        guard let zone = zoneUpdate.currentZoneDuration?.zone,
              let configuration = zoneUpdate.zoneGroup?.configuration else { return }
        let kind: WorkoutZoneKind
        if configuration.quantityType == HKQuantityType(.heartRate) {
            kind = .heartRate
        } else if configuration.quantityType == HKQuantityType(.cyclingPower) {
            kind = .cyclingPower
        } else {
            return
        }
        let reading = ZoneReading(index: zone.index + 1, count: configuration.zones.count)
        #if DEBUG
        CompanionDebugLog.zones.notice("zone update \(kind == .heartRate ? "hr" : "power", privacy: .public) Z\(reading.index, privacy: .public)/\(reading.count, privacy: .public)")
        #endif
        DispatchQueue.main.async { self.delegate?.hkDidUpdateZone(reading, kind: kind) }
    }
}

// MARK: - HKWorkoutSessionDelegate
extension HealthKitManager: HKWorkoutSessionDelegate {
    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        print("Workout session state: \(fromState.rawValue) -> \(toState.rawValue)")
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
        let message = error?.localizedDescription
        DispatchQueue.main.async { self.delegate?.hkRemoteDeviceDidDisconnect(message) }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        print("Workout session failed: \(error.localizedDescription)")
        DispatchQueue.main.async {
            self.delegate?.hkWorkoutSessionDidFail(error.localizedDescription)
        }
    }
}


