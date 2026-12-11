import BuildBeaconCore
import SwiftUI

extension BuildState {
    var tint: Color {
        switch self {
        case .running: return BeaconTheme.running
        case .queued: return BeaconTheme.queued
        case .succeeded: return BeaconTheme.succeeded
        case .failed: return BeaconTheme.failed
        case .canceled: return BeaconTheme.neutral
        }
    }
}

/// Deterministic relative timestamp formatter (supports fixedNow so Xcode Previews settle cleanly).
enum RelativeBuildTime {
    static func string(for date: Date, now: Date = Date()) -> String {
        let delta = max(0, Int(now.timeIntervalSince(date)))
        if delta < 45 { return "Just now" }
        if delta < 3600 { return "\(delta / 60)m ago" }
        if delta < 86_400 { return "\(delta / 3600)h ago" }
        let days = delta / 86_400
        if days == 1 { return "Yesterday" }
        if days < 7 { return "\(days)d ago" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// Second-precision relative age for per-app "Checked ..." freshness labels.
    static func checkedAgoString(for date: Date, now: Date = Date()) -> String {
        let delta = max(0, Int(now.timeIntervalSince(date)))
        if delta < 5 { return "just now" }
        if delta < 60 { return "\(delta)s ago" }
        if delta < 3600 { return "\(delta / 60)m ago" }
        if delta < 86_400 { return "\(delta / 3600)h ago" }
        return "\(delta / 86_400)d ago"
    }

    static func formattedDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        if mins >= 60 {
            return "\(mins / 60)h \(mins % 60)m"
        }
        if mins > 0 {
            return "\(mins)m \(String(format: "%02d", secs))s"
        }
        return "\(secs)s"
    }
}

/// Compact semantic status pill used in ProjectDetailView and MenuBarPopoverView.
struct BuildStateBadge: View {
    let state: BuildState
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 3 : 4) {
            Image(systemName: state.symbolName)
                .font(.system(size: compact ? 9 : 10, weight: .bold))
            Text(state.label)
                .font(.system(size: compact ? 10 : 10.5, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(state.tint)
        .padding(.horizontal, compact ? 6.5 : 8)
        .padding(.vertical, compact ? 2.5 : 3)
        .background(state.tint.opacity(0.14), in: Capsule())
    }
}

/// Minimal, Swiss-style status glyph used across Editorial build rows and headers.
struct MinimalStatusMark: View {
    let state: BuildState
    var isAnimating: Bool = false

    var body: some View {
        switch state {
        case .running:
            if isAnimating {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
                    let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
                    runningRing(rotation: phase * 360.0)
                }
            } else {
                runningRing(rotation: -45)
            }

        case .queued:
            ZStack {
                Circle()
                    .stroke(BeaconTheme.queued.opacity(0.28), lineWidth: 1.5)
                    .frame(width: 12.5, height: 12.5)
                Circle()
                    .fill(BeaconTheme.queued)
                    .frame(width: 5.5, height: 5.5)
            }
            .frame(width: 14, height: 14)

        case .succeeded:
            Image(systemName: "checkmark")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(BeaconTheme.succeeded)
                .frame(width: 14, height: 14)

        case .failed:
            Image(systemName: "xmark")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(BeaconTheme.failed)
                .frame(width: 14, height: 14)

        case .canceled:
            Circle()
                .stroke(Color.secondary.opacity(0.45), lineWidth: 1.5)
                .frame(width: 10, height: 10)
                .frame(width: 14, height: 14)
        }
    }

    private func runningRing(rotation: Double) -> some View {
        ZStack {
            Circle()
                .stroke(BeaconTheme.running.opacity(0.24), lineWidth: 1.8)
            Circle()
                .trim(from: 0, to: 0.65)
                .stroke(BeaconTheme.running, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .rotationEffect(.degrees(rotation))
        }
        .frame(width: 12.5, height: 12.5)
        .frame(width: 14, height: 14)
    }
}

/// Live-updating elapsed duration label that stays static when fixedNow or liveTick == false.
struct LiveDurationText: View {
    let build: CloudBuildRun
    var liveTick: Bool = true
    var fixedNow: Date? = nil

    var body: some View {
        if build.state.isActive && liveTick && fixedNow == nil {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(build.formattedDuration(now: context.date))
                    .monospacedDigit()
            }
        } else {
            Text(build.formattedDuration(now: fixedNow ?? Date()))
                .monospacedDigit()
        }
    }
}

/// Paired build start timestamp and elapsed/total build duration.
struct BuildTimingLabel: View {
    let build: CloudBuildRun
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var compact: Bool = true

    var body: some View {
        let fontSize: CGFloat = compact ? 10.5 : 11.5
        let iconSize: CGFloat = compact ? 9.5 : 10.5

        HStack(spacing: 5) {
            HStack(spacing: 3) {
                Image(systemName: "clock")
                    .font(.system(size: iconSize, weight: .medium))
                Text(build.formattedStartTime())
                    .font(.system(size: fontSize, weight: .medium))
                    .monospacedDigit()
            }
            .foregroundStyle(.secondary)
            .lineLimit(1)

            Text("·")
                .font(.system(size: fontSize))
                .foregroundStyle(.quaternary)

            HStack(spacing: 3) {
                Image(systemName: "timer")
                    .font(.system(size: iconSize, weight: .medium))
                LiveDurationText(build: build, liveTick: liveTick, fixedNow: fixedNow)
                    .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
            }
            .foregroundStyle(build.state.isActive ? build.state.tint : (compact ? .secondary : .primary))
            .lineLimit(1)
        }
    }
}

/// Tactile vertical health-bar strip visualizing recent run outcomes from oldest to newest.
struct BuildHealthStrip: View {
    let runs: [CloudBuildRun]
    var maxBars: Int = 8
    var barWidth: CGFloat = 4
    var barHeight: CGFloat = 14

    var body: some View {
        let slice = Array(runs.prefix(maxBars).reversed())
        HStack(spacing: 3) {
            ForEach(slice) { run in
                Capsule()
                    .fill(run.state.tint.opacity(run.state == .canceled ? 0.45 : 0.92))
                    .frame(width: barWidth, height: barHeight)
                    .help(tooltip(for: run))
            }
        }
    }

    private func tooltip(for run: CloudBuildRun) -> String {
        let number = run.buildNumber.map { "#\($0) · " } ?? ""
        return "\(number)\(run.workflowName) · \(run.formattedStartTime()) · \(run.formattedDuration()) · \(run.state.label)"
    }
}

/// Restrained coding-agent watch pill shared across build rows and run history.
struct AgentWatchBadge: View {
    let labels: [String]

    var body: some View {
        if let first = labels.first {
            HStack(spacing: 3.5) {
                Image(systemName: "sparkle")
                    .font(.system(size: 8, weight: .bold))
                Text(labels.count > 1 ? "\(first) +\(labels.count - 1)" : first)
                    .font(.system(size: 9.5, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(BeaconTheme.agentTint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(BeaconTheme.agentTint.opacity(0.11), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(BeaconTheme.agentTint.opacity(0.22), lineWidth: 0.5)
            )
        }
    }
}

/// Editorial, restrained build row with clean Swiss typography and zero visual clutter.
struct BuildRowView: View {
    let build: CloudBuildRun
    var projectName: String = ""
    var watchedBy: [String] = []
    var isStale: Bool = false
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var showTimestamp: Bool = true
    var onInspect: (() -> Void)? = nil
    var onOpen: (URL) -> Void

    @State private var isHovering = false

    private var displayTitle: String {
        projectName.isEmpty
            ? build.workflowName
            : BeaconTheme.cleanWorkflowName(build.workflowName, projectName: projectName)
    }

    private var rowTint: Color {
        if isHovering { return Color.primary.opacity(0.045) }
        guard !isStale else { return .clear }
        if build.state == .running { return BeaconTheme.running.opacity(0.03) }
        if build.state == .failed { return BeaconTheme.failed.opacity(0.025) }
        return .clear
    }

    private var leadingAccent: Color? {
        guard !isStale else { return BeaconTheme.queued.opacity(0.45) }
        switch build.state {
        case .running: return BeaconTheme.running.opacity(0.80)
        case .failed: return BeaconTheme.failed.opacity(0.75)
        case .queued: return BeaconTheme.queued.opacity(0.65)
        case .succeeded, .canceled: return nil
        }
    }

    var body: some View {
        Button {
            if let onInspect {
                onInspect()
            } else if let url = build.webURL {
                onOpen(url)
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                MinimalStatusMark(
                    state: build.state,
                    isAnimating: !isStale && liveTick && fixedNow == nil && build.state == .running
                )
                .saturation(isStale ? 0.15 : 1.0)
                .opacity(isStale ? 0.55 : 1.0)

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 6) {
                        Text(displayTitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if let number = build.buildNumber {
                            Text("#\(number)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }

                        AgentWatchBadge(labels: watchedBy)
                    }

                    if let message = build.commitMessage, !message.isEmpty {
                        Text(message)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    if build.state == .failed, let summary = build.failureSummary, !summary.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 9))
                            Text(summary)
                                .font(.system(size: 11, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundStyle(BeaconTheme.failed.opacity(0.92))
                    }
                }

                Spacer(minLength: 10)

                HStack(spacing: 8) {
                    VStack(alignment: .trailing, spacing: 2) {
                        LiveDurationText(build: build, liveTick: liveTick, fixedNow: fixedNow)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(build.state.isActive ? build.state.tint : .secondary)

                        if showTimestamp {
                            Text(RelativeBuildTime.string(for: build.effectiveStartDate, now: fixedNow ?? Date()))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Image(systemName: onInspect != nil ? "chevron.right" : "arrow.up.right")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(isHovering && (onInspect != nil || build.webURL != nil) ? Color.secondary : Color.clear)
                        .frame(width: 10)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .opacity(isStale ? 0.68 : 1.0)
            .background(rowTint)
            .overlay(alignment: .leading) {
                if let accent = leadingAccent {
                    Rectangle()
                        .fill(accent)
                        .frame(width: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .help(onInspect != nil ? "Inspect build details" : (build.webURL?.absoluteString ?? "Open build logs"))
    }
}
