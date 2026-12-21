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
                RideView(state: session.state, ftpWatts: session.ftpWatts, onDone: session.dismissEndedRide)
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
    /// The FTP in the last zone context the phone sent (ride-zone-bars AC4).
    let ftpWatts: Double?
    let onDone: () -> Void
    @Environment(\.verticalSizeClass) private var verticalSizeClass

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

    @ViewBuilder
    private func content(_ snapshot: LiveRideSnapshot) -> some View {
        if verticalSizeClass == .compact {
            landscape(snapshot)
        } else {
            portrait(snapshot)
        }
    }

    /// Portrait (ride-zone-bars AC4): lead block, heart-rate block, grid.
    private func portrait(_ snapshot: LiveRideSnapshot) -> some View {
        let kind = PhoneWorkoutKind(snapshotRaw: snapshot.workoutType)
        let unit = snapshot.distanceUnit
        return VStack(spacing: 16) {
            leadBlock(snapshot, kind: kind, compact: false)
            Divider()
            heartRateBlock(snapshot, compact: false)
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

    /// Landscape (ride-zone-bars AC5): lead, heart rate, then a metrics box.
    private func landscape(_ snapshot: LiveRideSnapshot) -> some View {
        let kind = PhoneWorkoutKind(snapshotRaw: snapshot.workoutType)
        let unit = snapshot.distanceUnit
        return HStack(alignment: .top, spacing: 16) {
            leadBlock(snapshot, kind: kind, compact: true)
            heartRateBlock(snapshot, compact: true)
            VStack(spacing: 12) {
                ListMetric(title: "Time", value: CompanionFormatter.elapsed(snapshot.elapsedSeconds), identifier: "grid.time")
                ListMetric(title: "Cadence", value: CompanionFormatter.cadence(snapshot.cadenceRpm), identifier: "grid.cadence")
                if kind.leadsWithPower {
                    ListMetric(title: "Speed", value: CompanionFormatter.speed(snapshot.speedMps, unitRaw: unit), identifier: "grid.speed")
                } else {
                    ListMetric(title: "Power", value: CompanionFormatter.power(snapshot.powerWatts), identifier: "grid.power")
                }
                ListMetric(title: "Distance", value: CompanionFormatter.distance(snapshot.distanceMeters, unitRaw: unit), identifier: "grid.distance")
                ListMetric(title: "Calories", value: CompanionFormatter.calories(snapshot.activeKcal), identifier: "grid.calories")
            }
            .padding(14)
            .frame(width: 240)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.35), lineWidth: 1))
        }
    }

    /// Power with its zone bar on bike rides; speed with no bar otherwise.
    @ViewBuilder
    private func leadBlock(_ snapshot: LiveRideSnapshot, kind: PhoneWorkoutKind, compact: Bool) -> some View {
        if kind.leadsWithPower {
            ZoneBlock(
                value: CompanionFormatter.power(snapshot.powerWatts),
                bar: ZoneBarModel.power(snapshot.powerZone),
                zoneLabel: CompanionFormatter.powerZone(snapshot.powerZone, status: snapshot.powerZoneStatus),
                symbol: "bolt.fill",
                timeInZone: CompanionFormatter.zoneTime(snapshot.powerZoneSeconds),
                trailingValue: CompanionFormatter.percentOfFTP(watts: snapshot.powerWatts, ftp: ftpWatts),
                trailingTitle: CompanionFormatter.ftp(ftpWatts).map { compact ? "OF FTP" : "OF \($0)" },
                compact: compact,
                idPrefix: "hero",
                graphLabel: "Power zones"
            )
        } else {
            ZoneBlock(
                value: CompanionFormatter.speed(snapshot.speedMps, unitRaw: snapshot.distanceUnit),
                bar: nil,
                zoneLabel: nil,
                symbol: "",
                timeInZone: nil,
                trailingValue: nil,
                trailingTitle: nil,
                compact: compact,
                idPrefix: "hero",
                graphLabel: ""
            )
        }
    }

    private func heartRateBlock(_ snapshot: LiveRideSnapshot, compact: Bool) -> some View {
        ZoneBlock(
            value: CompanionFormatter.heartRate(snapshot.heartRateBpm),
            bar: ZoneBarModel.heartRate(snapshot.hrZone),
            zoneLabel: CompanionFormatter.zone(snapshot.hrZone),
            symbol: "heart.fill",
            timeInZone: CompanionFormatter.zoneTime(snapshot.hrZoneSeconds),
            trailingValue: snapshot.averageHeartRateBpm.map { "\(Int($0.rounded()))" },
            trailingTitle: snapshot.averageHeartRateBpm == nil ? nil : (compact ? "AVG" : "AVERAGE"),
            compact: compact,
            idPrefix: "hr",
            graphLabel: "Heart rate zones"
        )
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

/// A big value, its zone bar and the numbers under it (ride-zone-bars AC4,
/// AC5). Keeps the identifiers the locked UI test reads (AC7): `.value`
/// ("182 W"), `.zone` ("Z4") and `.graph` (the bar).
private struct ZoneBlock: View {
    let value: String
    /// nil: no bar (the speed lead).
    let bar: ZoneBarModel?
    let zoneLabel: String?
    let symbol: String
    let timeInZone: String?
    let trailingValue: String?
    let trailingTitle: String?
    let compact: Bool
    let idPrefix: String
    let graphLabel: String

    var body: some View {
        VStack(spacing: compact ? 4 : 6) {
            bigValue
            if let bar {
                ZoneBar(model: bar, symbol: symbol, zoneLabel: zoneLabel ?? CompanionFormatter.missing,
                        compact: compact, idPrefix: idPrefix)
                    .frame(height: compact ? 56 : 80)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(graphLabel)
                    .accessibilityIdentifier("\(idPrefix).graph")
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(timeInZone ?? CompanionFormatter.missing)
                            .font(compact ? .headline : .title2.bold())
                            .monospacedDigit()
                        Text("TIME IN ZONE")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let trailingValue, let trailingTitle {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(trailingValue)
                                .font(compact ? .headline : .title2.bold())
                                .monospacedDigit()
                            Text(trailingTitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// "182" large and "W" small; read out whole as "182 W".
    private var bigValue: some View {
        let parts = Self.split(value)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(parts.number)
                .font(.system(size: compact ? 40 : 60, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            if !parts.unit.isEmpty {
                Text(parts.unit.uppercased())
                    .font(compact ? .subheadline : .title3)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value)
        .accessibilityIdentifier("\(idPrefix).value")
    }

    private static func split(_ text: String) -> (number: String, unit: String) {
        guard let space = text.firstIndex(of: " ") else { return (text, "") }
        return (String(text[..<space]), String(text[text.index(after: space)...]))
    }
}

/// Zone blocks stepping up like stairs, zone 1 lowest and the top zone full
/// height. The current one is wider, full colour and labelled; the others are
/// dimmed (ride-zone-bars AC2, AC4). With no current zone every block is
/// dimmed and the label (e.g. "--" or "FTP pending") sits above them.
private struct ZoneBar: View {
    let model: ZoneBarModel
    let symbol: String
    let zoneLabel: String
    let compact: Bool
    let idPrefix: String

    /// The current block is this many times as wide as the others.
    private static let currentWidthFactor: CGFloat = 2.6
    private static let spacing: CGFloat = 4

    var body: some View {
        GeometryReader { geometry in
            let count = model.colors.count
            let hasCurrent = model.currentIndex != nil
            let units = CGFloat(count) + (hasCurrent ? Self.currentWidthFactor - 1 : 0)
            let unit = max(0, (geometry.size.width - Self.spacing * CGFloat(max(count - 1, 0))) / max(units, 1))
            let height = geometry.size.height
            HStack(alignment: .bottom, spacing: Self.spacing) {
                ForEach(Array(model.colors.enumerated()), id: \.offset) { index, color in
                    if index == model.currentIndex {
                        currentBlock(color: color, zone: index + 1)
                            .frame(width: unit * Self.currentWidthFactor, height: Self.stepHeight(index, of: count, in: height))
                    } else {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(color).opacity(0.38))
                            .frame(width: unit, height: Self.stepHeight(index, of: count, in: height))
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
            .overlay(alignment: .top) {
                if model.currentIndex == nil {
                    zoneText(zoneLabel)
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Zone 1 at 35% of the bar's height, rising evenly to 100% for the top zone.
    private static func stepHeight(_ index: Int, of count: Int, in height: CGFloat) -> CGFloat {
        let lowest: CGFloat = 0.35
        guard count > 1 else { return height }
        return height * (lowest + (1 - lowest) * CGFloat(index) / CGFloat(count - 1))
    }

    private func currentBlock(color: ZoneColor, zone: Int) -> some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color(color))
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 3) {
                    Image(systemName: symbol)
                    Text(compact ? "Z\(zone)" : "ZONE \(zone)")
                }
                .font((compact ? Font.caption : Font.subheadline).bold())
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(zoneLabel)
                .accessibilityIdentifier("\(idPrefix).zone")
            }
    }

    private func zoneText(_ text: String) -> some View {
        Text(text)
            .accessibilityIdentifier("\(idPrefix).zone")
    }
}

/// One row of the landscape metrics box (ride-zone-bars AC5).
private struct ListMetric: View {
    let title: String
    let value: String
    let identifier: String

    var body: some View {
        HStack {
            Text(title.uppercased())
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier(identifier)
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
