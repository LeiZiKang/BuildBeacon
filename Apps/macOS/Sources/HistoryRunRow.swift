import BuildBeaconCore
import SwiftUI

/// Spacious chronological run row inside ProjectDetailView.
struct HistoryRunRow: View {
    let build: CloudBuildRun
    let projectName: String
    let watchedBy: [String]
    var diagnostics: BuildFailureDiagnostics? = nil
    var isLoadingDiagnostics: Bool = false
    var isExpanded: Bool = false
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onInspect: (() -> Void)? = nil
    var onToggleExpand: (() -> Void)? = nil
    var onRefreshDiagnostics: (() -> Void)? = nil
    var onOpen: (URL) -> Void

    @State private var isHovering = false

    private var canExpandFailure: Bool {
        build.state == .failed && onToggleExpand != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                if let onInspect {
                    onInspect()
                } else if canExpandFailure {
                    onToggleExpand?()
                } else if let url = build.webURL {
                    onOpen(url)
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    MinimalStatusMark(
                        state: build.state,
                        isAnimating: liveTick && fixedNow == nil && build.state == .running
                    )
                    .frame(width: 20)

                    VStack(alignment: .leading, spacing: 3.5) {
                        HStack(spacing: 7) {
                            Text(BeaconTheme.cleanWorkflowName(build.workflowName, projectName: projectName))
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
                                .lineLimit(2)
                        }

                        if build.state == .failed,
                           let summary = diagnostics?.oneLineSummary ?? build.failureSummary,
                           !summary.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 9))
                                Text(summary)
                                    .font(.system(size: 11, design: .monospaced))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(BeaconTheme.failed.opacity(0.92))
                        }

                        HStack(spacing: 8) {
                            if let branch = build.branch {
                                Text(branch)
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                            if let sha = build.shortSHA {
                                Text(sha)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }

                    Spacer(minLength: 10)

                    VStack(alignment: .trailing, spacing: 3) {
                        LiveDurationText(build: build, liveTick: liveTick, fixedNow: fixedNow)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(build.state.isActive ? build.state.tint : .secondary)

                        Text(RelativeBuildTime.string(for: build.effectiveStartDate, now: fixedNow ?? Date()))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                    }

                    Image(systemName: onInspect != nil ? "chevron.right" : (canExpandFailure ? (isExpanded ? "chevron.up" : "chevron.down") : "arrow.up.right"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(canExpandFailure || isHovering ? Color.secondary : Color.clear)
                        .frame(width: 14)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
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
            .help(onInspect != nil ? "Inspect build details" : (canExpandFailure ? "Inspect build errors and test failures" : (build.webURL?.absoluteString ?? "Open build logs")))

            if isExpanded && build.state == .failed {
                FailureDiagnosticsPanel(
                    build: build,
                    diagnostics: diagnostics,
                    isLoading: isLoadingDiagnostics,
                    onRefresh: { onRefreshDiagnostics?() },
                    onOpenURL: onOpen
                )
            }
        }
    }

    private var rowTint: Color {
        if isHovering { return Color.primary.opacity(0.045) }
        if build.state == .running { return BeaconTheme.running.opacity(0.03) }
        if build.state == .failed { return BeaconTheme.failed.opacity(0.025) }
        return .clear
    }

    private var leadingAccent: Color? {
        switch build.state {
        case .running: return BeaconTheme.running.opacity(0.80)
        case .failed: return BeaconTheme.failed.opacity(0.75)
        case .queued: return BeaconTheme.queued.opacity(0.65)
        case .succeeded, .canceled: return nil
        }
    }
}
