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

/// Compact semantic status pill used across cards, history rows, and popovers.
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

/// Sleek, hairline-friendly build row (no nested box-in-box clutter).
struct BuildRowView: View {
    let build: CloudBuildRun
    var projectName: String = ""
    var watchedBy: [String] = []
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var showTimestamp: Bool = false
    var onOpen: (URL) -> Void

    @State private var isHovering = false

    private var displayTitle: String {
        projectName.isEmpty
            ? build.workflowName
            : BeaconTheme.cleanWorkflowName(build.workflowName, projectName: projectName)
    }

    var body: some View {
        Button {
            if let url = build.webURL {
                onOpen(url)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 10) {
                    statusGlyph
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 6) {
                            Text(displayTitle)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            if let number = build.buildNumber {
                                Text("#\(number)")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }

                            Spacer(minLength: 6)

                            LiveDurationText(build: build, liveTick: liveTick, fixedNow: fixedNow)
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(build.state.isActive ? build.state.tint : .secondary)

                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(isHovering ? Color.primary : Color.clear)
                        }

                        if let message = build.commitMessage, !message.isEmpty {
                            Text(message)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        HStack(spacing: 6) {
                            if let branch = build.branch {
                                HStack(spacing: 3) {
                                    Image(systemName: "arrow.triangle.branch")
                                        .font(.system(size: 9))
                                    Text(branch)
                                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                }
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                            }

                            if let sha = build.shortSHA {
                                Text(sha)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }

                            Text("·")
                                .foregroundStyle(.quaternary)

                            Text(build.formattedStartTime())
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)

                            if showTimestamp {
                                Text("·")
                                    .foregroundStyle(.quaternary)
                                Text(RelativeBuildTime.string(for: build.effectiveStartDate, now: fixedNow ?? Date()))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.tertiary)
                            }

                            if let firstAgent = watchedBy.first {
                                Spacer(minLength: 4)
                                HStack(spacing: 3) {
                                    Image(systemName: "cpu")
                                        .font(.system(size: 9, weight: .semibold))
                                    Text(watchedBy.count > 1 ? "\(firstAgent) +\(watchedBy.count - 1)" : firstAgent)
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.purple)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Color.purple.opacity(0.14), in: Capsule())
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                if build.state.isActive {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(build.state.tint.opacity(0.12))
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [build.state.tint.opacity(0.25), build.state.tint],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: proxy.size.width * (build.state == .running ? 0.62 : 0.22))
                        }
                    }
                    .frame(height: 2)
                }
            }
            .background(rowFill)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(build.webURL?.absoluteString ?? "Open build logs")
    }

    @ViewBuilder
    private var statusGlyph: some View {
        switch build.state {
        case .running:
            ZStack {
                Circle()
                    .stroke(BeaconTheme.running.opacity(0.28), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: 0.65)
                    .stroke(BeaconTheme.running, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-45))
            }
            .frame(width: 14, height: 14)

        case .queued:
            Image(systemName: "clock.fill")
                .font(.system(size: 13))
                .foregroundStyle(BeaconTheme.queued)
                .frame(width: 14, height: 14)

        case .succeeded:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13.5))
                .foregroundStyle(BeaconTheme.succeeded)
                .frame(width: 14, height: 14)

        case .failed:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 13.5))
                .foregroundStyle(BeaconTheme.failed)
                .frame(width: 14, height: 14)

        case .canceled:
            Image(systemName: "minus.circle.fill")
                .font(.system(size: 13.5))
                .foregroundStyle(.secondary)
                .frame(width: 14, height: 14)
        }
    }

    private var rowFill: Color {
        if isHovering {
            return build.state.isActive ? build.state.tint.opacity(0.10) : Color.primary.opacity(0.045)
        }
        return build.state.isActive ? build.state.tint.opacity(0.05) : .clear
    }
}
