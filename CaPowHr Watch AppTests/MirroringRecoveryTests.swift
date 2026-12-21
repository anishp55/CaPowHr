//
//  MirroringRecoveryTests.swift
//  CaPowHr Watch AppTests
//
//  Acceptance tests for docs/specs/mirroring-recovery.md (pure types only).
//  AC5 is covered by the existing ride tests passing unchanged; AC8, AC9 and
//  the wiring of AC6, AC7a and AC10 are UI, simulator or device checks.
//

import Testing
import Foundation
@testable import CaPowHr_Watch_App

struct MirroringRecoveryTests {

    // MARK: - Helpers

    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date {
        t0.addingTimeInterval(seconds)
    }

    /// A policy for a ride whose session reached running at t0, with the
    /// first attempt (number 1) in flight.
    private func runningPolicy() -> MirroringRecoveryPolicy {
        var policy = MirroringRecoveryPolicy()
        policy.requestMirroring(at: at(0))
        policy.sessionRunning(at: at(0))
        return policy
    }

    /// A policy whose first attempt succeeded at t0.
    private func mirroringPolicy() -> MirroringRecoveryPolicy {
        var policy = runningPolicy()
        policy.attemptFinished(attempt: 1, success: true, at: at(0))
        return policy
    }

    private func snapshot(sentAt: TimeInterval) -> LiveRideSnapshot {
        LiveRideSnapshot(
            sentAt: at(sentAt),
            workoutType: "indoorCycle",
            distanceUnit: "miles",
            isPaused: false,
            elapsedSeconds: 60,
            powerWatts: 150,
            heartRateBpm: 130,
            cadenceRpm: 85,
            speedMps: 8,
            distanceMeters: 480,
            activeKcal: 9,
            hrZone: ZoneReading(index: 1, count: 5),
            powerZone: ZoneReading(index: 2, count: 7),
            powerZoneStatus: .custom
        )
    }

    // MARK: - AC1: attempts and backoff

    @Test("AC1: the first attempt starts when the session is running and mirroring was asked for")
    func ac1_firstAttempt() {
        var policy = MirroringRecoveryPolicy()
        let r1 = policy.requestMirroring(at: at(0))
        #expect(r1 == [])
        let r2 = policy.sessionRunning(at: at(0))
        #expect(r2 == [.startMirroring(attempt: 1)])
    }

    @Test("AC1: failed attempts retry after 2, 4, 8, 16, then 30 s each time")
    func ac1_backoff() {
        var policy = runningPolicy()
        // Attempt n starts at these times when every attempt fails at once.
        let starts: [TimeInterval] = [0, 2, 6, 14, 30, 60, 90]
        for n in 1..<starts.count {
            policy.attemptFinished(attempt: n, success: false, at: at(starts[n - 1]))
            let r3 = policy.tick(at: at(starts[n] - 0.1))
            #expect(r3 == [], "attempt \(n + 1) early")
            let r4 = policy.tick(at: at(starts[n]))
            #expect(r4 == [.startMirroring(attempt: n + 1)], "attempt \(n + 1)")
        }
    }

    @Test("AC1: no more attempts once mirroring is up")
    func ac1_stopsWhenUp() {
        var policy = runningPolicy()
        policy.attemptFinished(attempt: 1, success: true, at: at(1))
        #expect(policy.isMirroring)
        let r5 = policy.tick(at: at(100))
        #expect(r5 == [])
    }

    @Test("AC1: no attempts after the ride ends, or without a ride")
    func ac1_stopsWhenRideEnds() {
        var policy = runningPolicy()
        policy.attemptFinished(attempt: 1, success: false, at: at(0))
        let r6 = policy.tick(at: at(2))
        #expect(r6 == [.startMirroring(attempt: 2)])
        policy.attemptFinished(attempt: 2, success: false, at: at(2))
        policy.rideEnded()
        let r7 = policy.tick(at: at(100))
        #expect(r7 == [])
        let r8 = policy.requestMirroring(at: at(101))
        #expect(r8 == [])
        #expect(!policy.isMirroring)
    }

    // MARK: - AC2: timeouts

    @Test("AC2: an attempt with no completion after 5 s counts as failed")
    func ac2_timeout() {
        var policy = runningPolicy()
        let r9 = policy.tick(at: at(4.9))
        #expect(r9 == [])
        let r10 = policy.tick(at: at(5))
        #expect(r10 == [])       // timed out; retry 2 s later
        let r11 = policy.tick(at: at(6.9))
        #expect(r11 == [])
        let r12 = policy.tick(at: at(7))
        #expect(r12 == [.startMirroring(attempt: 2)])
    }

    @Test("AC2: a late failure from a timed-out attempt changes nothing")
    func ac2_lateFailureIgnored() {
        var policy = runningPolicy()
        policy.tick(at: at(5))
        policy.attemptFinished(attempt: 1, success: false, at: at(6))
        #expect(!policy.isMirroring)
        let r13 = policy.tick(at: at(7))
        #expect(r13 == [.startMirroring(attempt: 2)])
    }

    @Test("AC2: a late success from a timed-out attempt counts")
    func ac2_lateSuccessCounts() {
        var policy = runningPolicy()
        policy.tick(at: at(5))
        let r14 = policy.tick(at: at(7))
        #expect(r14 == [.startMirroring(attempt: 2)])
        policy.attemptFinished(attempt: 1, success: true, at: at(8))
        #expect(policy.isMirroring)
        let r15 = policy.tick(at: at(100))
        #expect(r15 == [])
    }

    // MARK: - AC3: one attempt at a time

    @Test("AC3: asking twice and the change to running make one attempt")
    func ac3_singleAttempt() {
        var policy = MirroringRecoveryPolicy()
        var effects = policy.requestMirroring(at: at(0))
        effects += policy.sessionRunning(at: at(0))
        effects += policy.requestMirroring(at: at(0.5))
        effects += policy.tick(at: at(1))
        effects += policy.tick(at: at(4))
        #expect(effects == [.startMirroring(attempt: 1)])
    }

    // MARK: - AC4: probes after a disconnect

    @Test("AC4: after a disconnect, one probe send every 3 s and a retry 2 s later")
    func ac4_probesAfterDisconnect() {
        var policy = mirroringPolicy()
        let r16 = policy.snapshotSendDue(at: at(1))
        #expect(r16)
        let r17 = policy.snapshotSendDue(at: at(2))
        #expect(r17)
        policy.remoteDisconnected(at: at(10))
        #expect(!policy.isMirroring)
        let r18 = policy.snapshotSendDue(at: at(10))
        #expect(r18)
        let r19 = policy.snapshotSendDue(at: at(11))
        #expect(!r19)
        let r20 = policy.tick(at: at(11.9))
        #expect(r20 == [])
        let r21 = policy.tick(at: at(12))
        #expect(r21 == [.startMirroring(attempt: 2)])
        let r22 = policy.snapshotSendDue(at: at(12.9))
        #expect(!r22)
        let r23 = policy.snapshotSendDue(at: at(13))
        #expect(r23)
    }

    @Test("AC4: a probe that succeeds brings back the 1 Hz sends")
    func ac4_probeRestores() {
        var policy = mirroringPolicy()
        policy.remoteDisconnected(at: at(10))
        let r24 = policy.snapshotSendDue(at: at(10))
        #expect(r24)
        policy.sendFinished(success: true, at: at(10.5))
        #expect(policy.isMirroring)
        let r25 = policy.snapshotSendDue(at: at(11))
        #expect(r25)
        let r26 = policy.snapshotSendDue(at: at(12))
        #expect(r26)
    }

    @Test("AC4: a probe that fails changes nothing else")
    func ac4_failedProbe() {
        var policy = mirroringPolicy()
        policy.remoteDisconnected(at: at(10))
        let r27 = policy.snapshotSendDue(at: at(10))
        #expect(r27)
        policy.sendFinished(success: false, at: at(10.5))
        #expect(!policy.isMirroring)
        let r28 = policy.snapshotSendDue(at: at(11))
        #expect(!r28)
        let r29 = policy.tick(at: at(12))
        #expect(r29 == [.startMirroring(attempt: 2)])
    }

    // MARK: - AC6: WatchConnectivity fallback

    @Test("AC6: the fallback starts after 10 s without mirroring and stops when it's up")
    func ac6_fallbackAtStart() {
        var policy = runningPolicy()
        policy.attemptFinished(attempt: 1, success: false, at: at(0))
        let r30 = policy.tick(at: at(2))
        #expect(r30 == [.startMirroring(attempt: 2)])
        #expect(!policy.usesFallback(at: at(9.9)))
        #expect(policy.usesFallback(at: at(10)))
        policy.attemptFinished(attempt: 2, success: true, at: at(11))
        #expect(policy.isMirroring)
        #expect(!policy.usesFallback(at: at(12)))
    }

    @Test("AC6: the fallback starts 10 s after a disconnect")
    func ac6_fallbackAfterDisconnect() {
        var policy = mirroringPolicy()
        #expect(!policy.usesFallback(at: at(15)))
        policy.remoteDisconnected(at: at(20))
        #expect(!policy.usesFallback(at: at(29.9)))
        #expect(policy.usesFallback(at: at(30)))
    }

    @Test("AC6: no fallback once the ride ends")
    func ac6_noFallbackWithoutRide() {
        var policy = runningPolicy()
        #expect(policy.usesFallback(at: at(10)))
        policy.rideEnded()
        #expect(!policy.usesFallback(at: at(11)))
    }

    // MARK: - AC7: phone keeps the ride when a session arrives mid-ride

    @Test("AC7: a session arriving mid-ride keeps the live ride and its history")
    func ac7_keepsLiveRide() {
        var state = CompanionRideState()
        state.mirroredSessionArrived(at: at(0))
        state.receive(snapshot(sentAt: 1), at: at(1))
        state.receive(snapshot(sentAt: 2), at: at(2))
        let before = state
        state.mirroredSessionArrived(at: at(3))
        #expect(state == before)
        // An older snapshot is still dropped (ios-companion AC7).
        state.receive(snapshot(sentAt: 1.5), at: at(4))
        #expect(state.lastSnapshot?.sentAt == at(2))
    }

    @Test("AC7: a session arriving while idle or after a ride starts a new ride")
    func ac7_newRide() {
        var state = CompanionRideState()
        state.mirroredSessionArrived(at: at(0))
        #expect(state.phase == .waiting)
        state.receive(snapshot(sentAt: 1), at: at(1))
        state.sessionEnded()
        state.mirroredSessionArrived(at: at(10))
        #expect(state.phase == .waiting)
        #expect(state.lastReceivedAt == nil)
    }

    // MARK: - AC7a: the phone asks for mirroring

    @Test("AC7a: MirroringRequest round-trips with v = 1 and rejects bad data")
    func ac7a_requestCodec() throws {
        let request = MirroringRequest(sentAt: at(5))
        let decoded = try #require(MirroringRequest.decode(request.encoded()))
        #expect(decoded == request)
        #expect(decoded.v == 1)

        var future = request
        future.v = 2
        #expect(MirroringRequest.decode(future.encoded()) == nil)
        var other = request
        other.kind = "somethingElse"
        #expect(MirroringRequest.decode(other.encoded()) == nil)
        #expect(MirroringRequest.decode(Data("not json".utf8)) == nil)
    }

    @Test("AC7a: a request and a snapshot can't be decoded as each other")
    func ac7a_notConfused() {
        let requestData = MirroringRequest(sentAt: at(5)).encoded()
        #expect(!requestData.isEmpty)
        #expect(LiveRideSnapshot.decode(requestData) == nil)
        #expect(MirroringRequest.decode(snapshot(sentAt: 5).encoded()) == nil)
    }

    @Test("AC7a: a phone request mid-ride retries now, resets the backoff and starts the fallback")
    func ac7a_phoneRequestDuringRide() {
        var policy = runningPolicy()
        // Three failures: the next retry would be at 14 s.
        policy.attemptFinished(attempt: 1, success: false, at: at(0))
        policy.tick(at: at(2))
        policy.attemptFinished(attempt: 2, success: false, at: at(2))
        policy.tick(at: at(6))
        policy.attemptFinished(attempt: 3, success: false, at: at(6))
        let r31 = policy.tick(at: at(8))
        #expect(r31 == [])
        let r32 = policy.phoneRequested(at: at(8))
        #expect(r32 == [.startMirroring(attempt: 4)])
        #expect(policy.usesFallback(at: at(8)))
        policy.attemptFinished(attempt: 4, success: false, at: at(9))
        let r33 = policy.tick(at: at(11))
        #expect(r33 == [.startMirroring(attempt: 5)])   // backoff restarted at 2 s
    }

    @Test("AC7a: a phone request while the watch thinks it's mirroring still recovers")
    func ac7a_phoneRequestWhileMirroring() {
        var policy = mirroringPolicy()
        let r34 = policy.phoneRequested(at: at(20))
        #expect(r34 == [.startMirroring(attempt: 2)])
        #expect(!policy.isMirroring)
        #expect(policy.usesFallback(at: at(20)))
        let r35 = policy.snapshotSendDue(at: at(20))
        #expect(r35)
        policy.sendFinished(success: true, at: at(21))
        #expect(policy.isMirroring)
        #expect(!policy.usesFallback(at: at(22)))
    }

    @Test("AC7a: a phone request with no ride is ignored")
    func ac7a_phoneRequestWithoutRide() {
        var policy = MirroringRecoveryPolicy()
        let r36 = policy.phoneRequested(at: at(0))
        #expect(r36 == [])
        #expect(!policy.usesFallback(at: at(0)))
        #expect(!policy.isMirroring)
    }

    // MARK: - AC10: the watch's own ride log

    @Test("AC10: the log keeps the last 3 rides")
    func ac10_keepsLastThreeRides() {
        var log = RideLogStore()
        for ride in 1...4 {
            log.beginRide(startedAt: at(Double(ride) * 3600))
            log.append("event from ride \(ride)")
        }
        #expect(log.rides.count == 3)
        #expect(!log.exportText.contains("event from ride 1"))
        #expect(log.exportText.contains("event from ride 2"))
        #expect(log.exportText.contains("event from ride 4"))
        #expect(log.rides.allSatisfy { $0.first?.hasPrefix("ride ") == true })
    }

    @Test("AC10: the log stays within 1 MB, dropping the oldest lines first")
    func ac10_capsSize() {
        var log = RideLogStore()
        log.beginRide(startedAt: at(0))
        let filler = String(repeating: "x", count: 990)
        for n in 0..<1_200 {
            let id = String(n)
            log.append(String(repeating: "0", count: 5 - id.count) + id + " " + filler)
        }
        #expect(log.byteCount <= RideLogStore.maxBytes)
        #expect(log.byteCount > RideLogStore.maxBytes - 2_000)
        #expect(log.exportText.contains("01199 "))
        #expect(!log.exportText.contains("00000 "))
        #expect(log.rides.first?.first?.hasPrefix("ride ") == true)
    }

    @Test("AC10: a line with no ride started opens one")
    func ac10_appendWithoutRide() {
        var log = RideLogStore()
        log.append("early line")
        #expect(log.rides.count == 1)
        #expect(log.exportText.contains("early line"))
    }
}
