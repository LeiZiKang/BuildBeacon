import AppKit
import BuildBeaconCore
import SwiftUI

/// Inline failure diagnostic breakdown rendered inside ProjectDetailView for failed builds.
struct FailureDiagnosticsPanel: View {
    let build: CloudBuildRun
    let diagnostics: BuildFailureDiagnostics?
    let isLoading: Bool
    var onRefresh: () -> Void
    var onOpenURL: (URL) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var copiedReport = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isLoading && diagnostics == nil {
                loadingRow
            } else if let diagnostics, diagnostics.hasDetails {
                diagnosticsContent(diagnostics)
            } else {
                emptyDiagnosticsRow
            }

            footerBar
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(BeaconTheme.failed.opacity(colorScheme == .dark ? 0.06 : 0.04))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)
        }
    }

    private var loadingRow: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
            Text("Fetching build issues and test failures…")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
    }

    private var emptyDiagnosticsRow: some View {
        Text("No structured compiler or test issues were returned by \(build.source.displayName). Open the build report in the browser for raw logs.")
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func diagnosticsContent(_ diag: BuildFailureDiagnostics) -> some View {
        if !diag.failedActions.isEmpty {
            actionPills(diag.failedActions)
        }

        if !diag.errorIssues.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                sectionHeading("Errors", count: diag.errorIssues.count)
                ForEach(diag.errorIssues.prefix(8)) { issue in
                    issueRow(issue)
                }
                if diag.errorIssues.count > 8 {
                    Text("+\(diag.errorIssues.count - 8) more errors — copy report or run `buildbeacon errors` for full list")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                }
            }
        }

        if !diag.testFailures.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                sectionHeading("Test Failures", count: diag.testFailures.count)
                ForEach(diag.testFailures.prefix(8)) { failure in
                    testFailureRow(failure)
                }
                if diag.testFailures.count > 8 {
                    Text("+\(diag.testFailures.count - 8) more test failures")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                }
            }
        }

        if let raw = diag.rawSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                sectionHeading("Summary", count: nil)
                Text(raw)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(8)
                    .textSelection(.enabled)
            }
        }
    }

    private func actionPills(_ actions: [BuildActionDiagnostic]) -> some View {
        HStack(spacing: 6) {
            ForEach(actions) { action in
                HStack(spacing: 4) {
                    Circle()
                        .fill(BeaconTheme.failed)
                        .frame(width: 5, height: 5)
                    Text(actionLabel(action))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(BeaconTheme.failed.opacity(0.11), in: Capsule())
            }
        }
    }

    private func actionLabel(_ action: BuildActionDiagnostic) -> String {
        var counts: [String] = []
        if action.errorCount > 0 { counts.append("\(action.errorCount) err") }
        if action.testFailureCount > 0 { counts.append("\(action.testFailureCount) test") }
        if counts.isEmpty { return action.name }
        return "\(action.name) · \(counts.joined(separator: ", "))"
    }

    private func sectionHeading(_ title: String, count: Int?) -> some View {
        HStack(spacing: 5) {
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(.secondary)
            if let count {
                Text("\(count)")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(BeaconTheme.failed)
            }
        }
    }

    private func issueRow(_ issue: BuildIssueDiagnostic) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let location = issue.locationLabel {
                    Text(location)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(BeaconTheme.failed)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                Text(issue.actionName)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            Text(issue.message)
                .font(.system(size: 11.5))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 8)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1)
                .fill(BeaconTheme.failed.opacity(0.55))
                .frame(width: 2)
        }
    }

    private func testFailureRow(_ failure: BuildTestFailureDiagnostic) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(failure.qualifiedName)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(BeaconTheme.failed)
                    .lineLimit(1)
                if let location = failure.locationLabel {
                    Text(location)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
            if let message = failure.message, !message.isEmpty {
                Text(message)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, 8)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1)
                .fill(BeaconTheme.queued.opacity(0.70))
                .frame(width: 2)
        }
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            if let diagnostics {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(diagnostics.formattedReport, forType: .string)
                    copiedReport = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.8))
                        copiedReport = false
                    }
                } label: {
                    Label(copiedReport ? "Copied" : "Copy for Agent", systemImage: copiedReport ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Button(action: onRefresh) {
                Label("Refresh", systemImage: "arrow.clockwise")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .disabled(isLoading)

            Spacer()

            if let url = build.webURL {
                Button {
                    onOpenURL(url)
                } label: {
                    Label("Open in Browser", systemImage: "arrow.up.right")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 2)
    }
}
