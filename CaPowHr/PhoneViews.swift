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
            #if DEBUG
            // UI tests (AC31): skip the Health sheet, which would cover the app.
            let skipHealth = UserDefaults.standard.bool(forKey: "skipHealthAuthorization")
            #else
            let skipHealth = false
            #endif
            if !skipHealth {
                await session.requestAuthorization()
                zonePublisher.publish()
            }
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
            if phase == .active {
                zonePublisher.publish()
                session.requestMirroringIfNeeded()
            }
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
                    zoneColor: ZonePalette.powerColor(snapshot.powerZone),
                    graph: state.history.power,
                    graphColor: ZonePalette.powerColor,
                    idPrefix: "hero"
                )
            } else {
                HeroMetric(
                    value: CompanionFormatter.speed(snapshot.speedMps, unitRaw: unit),
                    zoneLabel: nil,
                    zoneColor: .gray,
                    graph: nil,
                    graphColor: ZonePalette.powerColor,
                    idPrefix: "hero"
                )
            }
            HeroMetric(
                value: CompanionFormatter.heartRate(snapshot.heartRateBpm),
                zoneLabel: CompanionFormatter.zone(snapshot.hrZone),
                zoneColor: ZonePalette.heartRateColor(snapshot.hrZone),
                graph: state.history.heartRate,
                graphColor: ZonePalette.heartRateColor,
                idPrefix: "hr"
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

/// A big value with its zone label, and a 10-minute line graph (AC36).
private struct HeroMetric: View {
    let value: String
    let zoneLabel: String?
    let zoneColor: ZoneColor
    /// nil: no graph (the speed hero).
    let graph: [ChartPoint]?
    let graphColor: (ZoneReading?) -> ZoneColor
    let idPrefix: String

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(value)
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .accessibilityIdentifier("\(idPrefix).value")
                if let zoneLabel {
                    Text(zoneLabel)
                        .font(.title2.bold())
                        .foregroundStyle(Color(zoneColor))
                        .accessibilityIdentifier("\(idPrefix).zone")
                }
            }
            if let graph {
                ZoneLineGraph(points: graph, color: graphColor)
                    .frame(height: 72)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(idPrefix == "hr" ? "Heart rate graph" : "Power graph")
                    .accessibilityIdentifier("\(idPrefix).graph")
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The last 10 minutes as a line, each stretch coloured by its zone, with a
/// break at gaps over 5 s (AC35, AC36). Fills left to right, then scrolls.
private struct ZoneLineGraph: View {
    let points: [ChartPoint]
    let color: (ZoneReading?) -> ZoneColor

    /// Consecutive points that share a colour; each run starts at the last
    /// point of the run before it, so the line stays joined.
    private struct Run: Identifiable {
        let id: Int
        let color: ZoneColor
        let points: [ChartPoint]
    }

    private var runs: [Run] {
        var runs: [Run] = []
        for segment in RideHistory.segments(points) {
            var current: [ChartPoint] = []
            var currentColor: ZoneColor?
            for point in segment {
                let pointColor = color(point.zone)
                if let currentColor, pointColor != currentColor {
                    runs.append(Run(id: runs.count, color: currentColor, points: current))
                    current = [current.last!]
                }
                current.append(point)
                currentColor = pointColor
            }
            if let currentColor {
                runs.append(Run(id: runs.count, color: currentColor, points: current))
            }
        }
        return runs
    }

    var body: some View {
        GeometryReader { proxy in
            if let first = points.first, let last = points.last {
                let start = max(first.elapsed, last.elapsed - RideHistory.window)
                let values = points.map(\.value)
                let low = values.min() ?? 0
                let high = values.max() ?? 0
                let pad = max((high - low) * 0.15, 5)
                let yMin = low - pad
                let yMax = high + pad
                let place = { (point: ChartPoint) -> CGPoint in
                    CGPoint(
                        x: (point.elapsed - start) / RideHistory.window * proxy.size.width,
                        y: (1 - (point.value - yMin) / (yMax - yMin)) * proxy.size.height
                    )
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(.gray.opacity(0.12))
                    ForEach(runs) { run in
                        if run.points.count == 1 {
                            Circle()
                                .fill(Color(run.color))
                                .frame(width: 4, height: 4)
                                .position(place(run.points[0]))
                        } else {
                            Path { path in
                                path.move(to: place(run.points[0]))
                                for point in run.points.dropFirst() {
                                    path.addLine(to: place(point))
                                }
                            }
                            .stroke(Color(run.color), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        }
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 8).fill(.gray.opacity(0.12))
            }
        }
    }
}

extension Color {
    /// Display colours for `ZoneColor` (HR follows Apple Fitness).
    init(_ zone: ZoneColor) {
        switch zone {
        case .gray: self = .gray
        case .blue: self = Color(red: 0.33, green: 0.60, blue: 0.98)
        case .cyan: self = Color(red: 0.40, green: 0.90, blue: 0.85)
        case .lime: self = Color(red: 0.80, green: 0.95, blue: 0.25)
        case .green: self = .green
        case .yellow: self = .yellow
        case .orange: self = .orange
        case .red: self = .red
        case .pink: self = Color(red: 0.95, green: 0.20, blue: 0.45)
        case .purple: self = .purple
        }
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
