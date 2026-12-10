import BuildBeaconCore
import SwiftUI

/// Spacious chronological run row inside ProjectDetailView.
struct HistoryRunRow: View {
    let build: CloudBuildRun
    let projectName: String
    let watchedBy: [String]
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpen: (URL) -> Void

    @State private var isHovering = false

    var body: some View {
        Button {
            if let url = build.webURL {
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

                        if let firstAgent = watchedBy.first {
                            Text(firstAgent)
                                .font(.system(size: 9.5, weight: .semibold))
                                .lineLimit(1)
                                .foregroundStyle(.purple)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Color.purple.opacity(0.13), in: Capsule())
                        }
                    }

                    if let message = build.commitMessage, !message.isEmpty {
                        Text(message)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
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

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(isHovering ? Color.primary : Color.clear)
                    .frame(width: 14)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(isHovering ? Color.primary.opacity(0.04) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(build.webURL?.absoluteString ?? "Open build logs")
    }
}
