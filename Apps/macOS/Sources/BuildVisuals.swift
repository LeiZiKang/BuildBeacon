import BuildBeaconCore
import SwiftUI

extension BuildState {
    var tint: Color {
        switch self {
        case .running: return Color(red: 0.16, green: 0.56, blue: 0.98)
        case .queued: return Color(red: 0.95, green: 0.62, blue: 0.14)
        case .succeeded: return Color(red: 0.16, green: 0.74, blue: 0.44)
        case .failed: return Color(red: 0.90, green: 0.25, blue: 0.28)
        case .canceled: return .secondary
        }
    }
}

/// Compact status pill showing state icon and label.
struct BuildStateBadge: View {
    let state: BuildState

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: state.symbolName)
                .font(.system(size: 10, weight: .bold))
            Text(state.label)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(state.tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(state.tint.opacity(0.14), in: Capsule())
    }
}

/// Live-updating elapsed duration label that pauses cleanly in static Previews.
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

/// Single build row used inside both the menu bar popover and Wallboard cards.
struct BuildRowView: View {
    let build: CloudBuildRun
    var watchedBy: [String] = []
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpen: (URL) -> Void

    var body: some View {
        Button {
            if let url = build.webURL {
                onOpen(url)
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .fill(build.state.tint)
                    .frame(width: 8, height: 8)
                    .padding(.top, 5)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(build.workflowName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let number = build.buildNumber {
                            Text("#\(number)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        LiveDurationText(build: build, liveTick: liveTick, fixedNow: fixedNow)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(build.state.isActive ? build.state.tint : .secondary)
                    }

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
                        Spacer(minLength: 4)
                        BuildStateBadge(state: build.state)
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
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.14), in: Capsule())
                        .padding(.top, 2)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(build.state.isActive ? build.state.tint.opacity(0.07) : Color.primary.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(build.state.isActive ? build.state.tint.opacity(0.25) : Color.primary.opacity(0.06), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(build.webURL?.absoluteString ?? "Open in App Store Connect")
    }
}
