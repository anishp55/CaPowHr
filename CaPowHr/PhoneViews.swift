//
//  PhoneViews.swift
//  CaPowHr (iOS companion)
//
//  Start screen and ride screen (docs/specs/ios-companion.md, AC22–AC24).
//  Accessibility identifiers are used by the iOS UI tests (AC31).
//

import SwiftUI
import UIKit

struct PhoneRootView: View {
    @ObservedObject var session: CompanionSession
    let zonePublisher: ZoneContextPublisher
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if case .idle = session.state.phase {
                StartView(session: session)
            } else {
                RideView(state: session.state, onDone: session.dismissEndedRide)
            }
        }
        .task {
            await session.requestAuthorization()
            zonePublisher.publish()
            #if DEBUG
            CompanionDemoFeed.startIfRequested(session: session)
            #endif
        }
        .onChange(of: session.state.keepsScreenAwake) { _, awake in
            UIApplication.shared.isIdleTimerDisabled = awake && scenePhase == .active
        }
        .onChange(of: scenePhase) { _, phase in
            // AC24: never keep the screen on from the background.
            UIApplication.shared.isIdleTimerDisabled = phase == .active && session.state.keepsScreenAwake
            if phase == .active { zonePublisher.publish() }
        }
    }
}

// MARK: - Start screen (AC22)

struct StartView: View {
    @ObservedObject var session: CompanionSession

    var body: some View {
        VStack(spacing: 16) {
            Text("CaPowHr")
                .font(.largeTitle.bold())
            Text("Start a workout on your Apple Watch")
                .foregroundStyle(.secondary)
            ForEach(PhoneWorkoutKind.allCases) { kind in
                Button {
                    session.startRide(kind)
                } label: {
                    Text(kind.title)
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("start.\(kind.rawValue)")
            }
            if let error = session.startError {
                Text(error)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("start.error")
            }
        }
        .padding(24)
    }
}

// MARK: - Ride screen (AC23)

struct RideView: View {
    let state: CompanionRideState
    let onDone: () -> Void

    private var snapshot: LiveRideSnapshot? { state.lastSnapshot }
    private var isStale: Bool { if case .stale = state.phase { return true } else { return false } }
    private var isEnded: Bool { if case .ended = state.phase { return true } else { return false } }

    var body: some View {
        VStack(spacing: 12) {
            banner
            if let snapshot {
                content(snapshot)
                    .opacity(isStale ? 0.45 : 1)
            } else if !isEnded {
                Spacer()
                ProgressView("Waiting for watch…")
                    .accessibilityIdentifier("ride.waiting")
                Spacer()
            }
            if isEnded {
                Button("Done", action: onDone)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("ride.done")
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private var banner: some View {
        if isEnded {
            BannerText(text: "Ride ended", identifier: "ride.ended")
        } else if isStale {
            BannerText(text: "Waiting for watch…", identifier: "ride.stale")
        } else if snapshot?.isPaused == true {
            BannerText(text: "Paused", identifier: "ride.paused")
        }
    }

    private func content(_ snapshot: LiveRideSnapshot) -> some View {
        let kind = PhoneWorkoutKind(snapshotRaw: snapshot.workoutType)
        let unit = snapshot.distanceUnit
        return VStack(spacing: 12) {
            if kind.leadsWithPower {
                HeroMetric(
                    value: CompanionFormatter.power(snapshot.powerWatts),
                    zoneLabel: CompanionFormatter.powerZone(snapshot.powerZone, status: snapshot.powerZoneStatus),
                    zone: snapshot.powerZone,
                    valueID: "hero.value",
                    zoneID: "hero.zone"
                )
            } else {
                HeroMetric(
                    value: CompanionFormatter.speed(snapshot.speedMps, unitRaw: unit),
                    zoneLabel: nil,
                    zone: nil,
                    valueID: "hero.value",
                    zoneID: "hero.zone"
                )
            }
            HeroMetric(
                value: CompanionFormatter.heartRate(snapshot.heartRateBpm),
                zoneLabel: CompanionFormatter.zone(snapshot.hrZone),
                zone: snapshot.hrZone,
                valueID: "hr.value",
                zoneID: "hr.zone"
            )
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                GridMetric(title: "Time", value: CompanionFormatter.elapsed(snapshot.elapsedSeconds), identifier: "grid.time")
                GridMetric(title: "Cadence", value: CompanionFormatter.cadence(snapshot.cadenceRpm), identifier: "grid.cadence")
                if kind.leadsWithPower {
                    GridMetric(title: "Speed", value: CompanionFormatter.speed(snapshot.speedMps, unitRaw: unit), identifier: "grid.speed")
                } else {
                    GridMetric(title: "Power", value: CompanionFormatter.power(snapshot.powerWatts), identifier: "grid.power")
                }
                GridMetric(title: "Distance", value: CompanionFormatter.distance(snapshot.distanceMeters, unitRaw: unit), identifier: "grid.distance")
                GridMetric(title: "Calories", value: CompanionFormatter.calories(snapshot.activeKcal), identifier: "grid.calories")
            }
        }
    }
}

private struct BannerText: View {
    let text: String
    let identifier: String

    var body: some View {
        Text(text)
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(.yellow.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityIdentifier(identifier)
    }
}

private struct HeroMetric: View {
    let value: String
    let zoneLabel: String?
    let zone: ZoneReading?
    let valueID: String
    let zoneID: String

    var body: some View {
        VStack(spacing: 6) {
            if let zoneLabel {
                ZoneBand(label: zoneLabel, zone: zone)
                    .accessibilityIdentifier(zoneID)
            }
            Text(value)
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityIdentifier(valueID)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A coloured bar filled up to the current zone, with its label.
private struct ZoneBand: View {
    let label: String
    let zone: ZoneReading?

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.headline)
                .frame(minWidth: 44, alignment: .leading)
            GeometryReader { proxy in
                let fraction = zone.map { Double($0.index) / Double(max($0.count, 1)) } ?? 0
                ZStack(alignment: .leading) {
                    Capsule().fill(.gray.opacity(0.25))
                    Capsule().fill(ZoneBand.color(for: zone))
                        .frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: 12)
        }
    }

    static func color(for zone: ZoneReading?) -> Color {
        guard let zone else { return .gray }
        let palette: [Color] = [.gray, .blue, .green, .yellow, .orange, .red, .purple]
        let position = zone.count > 1
            ? Int((Double(zone.index - 1) / Double(zone.count - 1) * Double(palette.count - 1)).rounded())
            : 0
        return palette[min(max(position, 0), palette.count - 1)]
    }
}

private struct GridMetric: View {
    let title: String
    let value: String
    let identifier: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity)
    }
}
