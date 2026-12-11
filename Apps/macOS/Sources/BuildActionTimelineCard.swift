import BuildBeaconCore
import SwiftUI

/// Renders Xcode Cloud actions or GitHub Actions jobs + nested steps inside BuildDetailView.
struct BuildActionTimelineCard: View {
    let actions: [BuildActionDetail]
    let source: BuildDataSource
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpenURL: (URL) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(source == .githubActions ? "JOBS & STEPS" : "BUILD ACTIONS")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(actions.count) \(source == .githubActions ? "job" : "action")\(actions.count == 1 ? "" : "s")")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }

            VStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                    actionBlock(action)
                    if index < actions.count - 1 {
                        Rectangle()
                            .fill(BeaconTheme.hairline(for: colorScheme))
                            .frame(height: 1)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(BeaconTheme.cardSurface(for: colorScheme))
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75)
            )
        }
    }

    private func actionBlock(_ action: BuildActionDetail) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                MinimalStatusMark(
                    state: action.state,
                    isAnimating: liveTick && fixedNow == nil && action.state == .running
                )
                .frame(width: 18)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(action.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Text(action.actionType)
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }

                    if action.hasIssues {
                        issueCountLine(action)
                    }
                }

                Spacer(minLength: 8)

                Text(action.formattedDuration(now: fixedNow ?? Date()))
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(action.state.isActive ? action.state.tint : .secondary)

                if let url = action.webURL {
                    Button {
                        onOpenURL(url)
                    } label: {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Open job logs in browser")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if !action.steps.isEmpty {
                VStack(spacing: 0) {
                    ForEach(action.steps) { step in
                        stepRow(step)
                    }
                }
                .padding(.bottom, 8)
            }
        }
    }

    private func stepRow(_ step: BuildStepDetail) -> some View {
        HStack(spacing: 8) {
            MinimalStatusMark(
                state: step.state,
                isAnimating: liveTick && fixedNow == nil && step.state == .running
            )
            .scaleEffect(0.78)
            .frame(width: 14)

            Text("\(step.number).")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(minWidth: 18, alignment: .trailing)

            Text(step.name)
                .font(.system(size: 11.5, weight: step.state == .running || step.state == .failed ? .medium : .regular))
                .foregroundStyle(step.state == .failed ? BeaconTheme.failed : (step.state == .queued ? .secondary : .primary))
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(step.formattedDuration(now: fixedNow ?? Date()))
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(step.state == .running ? BeaconTheme.running : Color.secondary)
        }
        .padding(.leading, 32)
        .padding(.trailing, 14)
        .padding(.vertical, 4)
        .background(step.state == .failed ? BeaconTheme.failed.opacity(0.06) : (step.state == .running ? BeaconTheme.running.opacity(0.05) : .clear))
    }

    private func issueCountLine(_ action: BuildActionDetail) -> some View {
        HStack(spacing: 8) {
            if action.errorCount > 0 {
                Text("\(action.errorCount) error\(action.errorCount == 1 ? "" : "s")")
                    .foregroundStyle(BeaconTheme.failed)
            }
            if action.testFailureCount > 0 {
                Text("\(action.testFailureCount) test failure\(action.testFailureCount == 1 ? "" : "s")")
                    .foregroundStyle(BeaconTheme.failed)
            }
            let warns = action.warningCount + action.analyzerWarningCount
            if warns > 0 {
                Text("\(warns) warning\(warns == 1 ? "" : "s")")
                    .foregroundStyle(BeaconTheme.queued)
            }
        }
        .font(.system(size: 10.5, weight: .medium))
    }
}

/// Renders structured compiler errors, warnings, and test failures inside BuildDetailView.
struct BuildDiagnosticsSectionCard: View {
    let title: String
    let accent: Color
    let issues: [BuildIssueDiagnostic]
    let testFailures: [BuildTestFailureDiagnostic]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(issues) { issue in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            if let loc = issue.locationLabel {
                                Text(loc)
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(accent)
                                    .lineLimit(1)
                                    .truncationMode(.head)
                            }
                            Text(issue.actionName)
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                        Text(issue.message)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .padding(.leading, 8)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 1).fill(accent.opacity(0.65)).frame(width: 2)
                    }
                }

                ForEach(testFailures) { failure in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(failure.qualifiedName)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(BeaconTheme.failed)
                            if let loc = failure.locationLabel {
                                Text(loc)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        if let msg = failure.message {
                            Text(msg)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(.leading, 8)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 1).fill(BeaconTheme.queued.opacity(0.75)).frame(width: 2)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75))
        }
    }
}
