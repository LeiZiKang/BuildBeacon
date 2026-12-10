import BuildBeaconCore
import SwiftUI

extension BuildState {
    var tint: Color {
        switch self {
        case .running: return Color(red: 0.18, green: 0.56, blue: 0.99)
        case .queued: return Color(red: 0.95, green: 0.62, blue: 0.14)
        case .succeeded: return Color(red: 0.17, green: 0.75, blue: 0.46)
        case .failed: return Color(red: 0.92, green: 0.27, blue: 0.30)
        case .canceled: return .secondary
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
        .padding(.horizontal, compact ? 6 : 7.5)
        .padding(.vertical, compact ? 2 : 3)
        .background(state.tint.opacity(0.13), in: Capsule())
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

/// Paired build start timestamp ("Dec 10, 2026, 19:35") and elapsed/total build duration.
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

/// Refined build row with subtle hover surface and calm typography hierarchy.
struct BuildRowView: View {
    let build: CloudBuildRun
    var watchedBy: [String] = []
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var showTimestamp: Bool = false
    var onOpen: (URL) -> Void

    @State private var isHovering = false

    var body: some View {
        Button {
            if let url = build.webURL {
                onOpen(url)
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                statusDot
                    .padding(.top, 5)

                VStack(alignment: .leading, spacing: 3.5) {
                    HStack(spacing: 6) {
                        Text(build.workflowName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let number = build.buildNumber {
                            Text("#\(number)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                        Spacer(minLength: 4)
                        BuildStateBadge(state: build.state, compact: true)
                    }

                    BuildTimingLabel(
                        build: build,
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        compact: true
                    )

                    if build.branch != nil || build.shortSHA != nil {
                        HStack(spacing: 6) {
                            if let branch = build.branch {
                                Label(branch, systemImage: "arrow.triangle.branch")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            if let sha = build.shortSHA {
                                Text(sha)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                            if showTimestamp {
                                Text("·")
                                    .foregroundStyle(.quaternary)
                                Text(RelativeBuildTime.string(for: build.effectiveStartDate, now: fixedNow ?? Date()))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }

                    if let message = build.commitMessage, !message.isEmpty {
                        Text(message)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    if let firstAgent = watchedBy.first {
                        HStack(spacing: 4) {
                            Image(systemName: "cpu")
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(watchedBy.count > 1 ? "\(firstAgent) +\(watchedBy.count - 1)" : firstAgent)
                                .font(.system(size: 10, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(.purple)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.13), in: Capsule())
                        .padding(.top, 1)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(rowFill)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(build.webURL?.absoluteString ?? "Open build logs")
    }

    private var statusDot: some View {
        ZStack {
            if build.state.isActive {
                Circle()
                    .fill(build.state.tint.opacity(0.24))
                    .frame(width: 13, height: 13)
            }
            Circle()
                .fill(build.state.tint)
                .frame(width: 7, height: 7)
        }
        .frame(width: 13, height: 13)
    }

    private var rowFill: Color {
        if isHovering {
            return build.state.isActive ? build.state.tint.opacity(0.11) : Color.primary.opacity(0.065)
        }
        return build.state.isActive ? build.state.tint.opacity(0.065) : Color.primary.opacity(0.025)
    }
}
