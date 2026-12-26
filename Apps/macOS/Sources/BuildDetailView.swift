import AppKit
import BuildBeaconCore
import SwiftUI

/// Full drill-down detail view for any single build run (running, queued, failed, succeeded, or canceled).
struct BuildDetailView: View {
    let run: CloudBuildRun
    @Bindable var store: BuildMonitorStore
    var backLabel: String = "All Projects"
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onBack: () -> Void
    var onOpenProjectHistory: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var copiedSummary = false
    @State private var copiedSHA = false

    private var liveRun: CloudBuildRun {
        store.latestRun(matching: run.id, fallback: run)
    }

    private var detail: BuildRunDetail? {
        store.buildDetail(for: liveRun.id)
    }

    private var isLoading: Bool {
        store.isLoadingDetail(for: liveRun.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroHeader
                    metadataStrip

                    if let error = store.detailError(for: liveRun.id) {
                        errorBanner(error)
                    }

                    if isLoading && detail == nil {
                        loadingCard
                    } else if let detail {
                        detailBody(detail)
                    } else {
                        emptyDetailCard
                    }
                }
                .padding(22)
            }
        }
        .background(BeaconTheme.canvasBackground(for: colorScheme))
        .task(id: liveRun) {
            await store.loadBuildDetail(for: liveRun)
            guard liveTick && fixedNow == nil else { return }
            while !Task.isCancelled && liveRun.state.isActive {
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled else { break }
                await store.loadBuildDetail(for: liveRun, force: true)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                    Text(backLabel)
                        .font(.system(size: 12.5, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            if let onOpenProjectHistory {
                Button(action: onOpenProjectHistory) {
                    Text("History")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Button {
                Task { await store.loadBuildDetail(for: liveRun, force: true) }
            } label: {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.7)
                        .frame(width: 14, height: 14)
                } else {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .disabled(isLoading)

            Button(action: copyBuildSummary) {
                Label(
                    copiedSummary ? "Copied" : (liveRun.state == .failed ? "Copy for Agent" : "Copy"),
                    systemImage: copiedSummary ? "checkmark" : "doc.on.doc"
                )
                .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if let url = liveRun.webURL {
                Button {
                    openURL(url)
                } label: {
                    Label("Open", systemImage: "arrow.up.right")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }

    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                MinimalStatusMark(
                    state: liveRun.state,
                    isAnimating: liveTick && fixedNow == nil && liveRun.state == .running
                )
                .scaleEffect(1.25)
                .frame(width: 24, height: 24)

                Text(BeaconTheme.cleanWorkflowName(liveRun.workflowName, projectName: liveRun.projectName))
                    .font(.system(size: 19, weight: .bold))
                    .lineLimit(1)

                if let num = liveRun.buildNumber {
                    Text("#\(num)")
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }

                BuildStateBadge(state: liveRun.state)
                Spacer()
            }

            HStack(spacing: 8) {
                Text(liveRun.projectName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("·").foregroundStyle(.quaternary)
                Label(liveRun.source.displayName, systemImage: liveRun.source.symbolName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                if let branch = liveRun.branch {
                    Text("·").foregroundStyle(.quaternary)
                    Label(branch, systemImage: "arrow.triangle.branch")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                if let sha = liveRun.shortSHA {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(liveRun.commitSHA ?? sha, forType: .string)
                        copiedSHA = true
                        Task {
                            try? await Task.sleep(for: .seconds(1.5))
                            copiedSHA = false
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text(copiedSHA ? "Copied" : sha)
                                .font(.system(size: 11, design: .monospaced))
                            Image(systemName: copiedSHA ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 9))
                        }
                        .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy full commit SHA")
                }
            }

            if let message = liveRun.commitMessage, !message.isEmpty {
                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }

    private var metadataStrip: some View {
        HStack(spacing: 0) {
            metricCell(label: "Started", value: liveRun.formattedStartTime(), tint: .primary)
            dividerLine
            VStack(alignment: .leading, spacing: 3) {
                Text("Duration")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                LiveDurationText(build: liveRun, liveTick: liveTick, fixedNow: fixedNow)
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(liveRun.state.isActive ? liveRun.state.tint : .primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .frame(minWidth: 110, alignment: .leading)
            dividerLine
            metricCell(label: "Diagnostics", value: diagnosticsHeadline, tint: diagnosticsTint)
            Spacer(minLength: 0)
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75))
    }

    private var diagnosticsHeadline: String {
        guard let detail else {
            return liveRun.state.isActive ? "Running…" : "—"
        }
        if detail.totalErrorCount > 0 || detail.totalTestFailureCount > 0 {
            var parts: [String] = []
            if detail.totalErrorCount > 0 { parts.append("\(detail.totalErrorCount) err") }
            if detail.totalTestFailureCount > 0 { parts.append("\(detail.totalTestFailureCount) test") }
            if detail.totalWarningCount > 0 { parts.append("\(detail.totalWarningCount) warn") }
            return parts.joined(separator: " · ")
        }
        if detail.totalWarningCount > 0 {
            return "\(detail.totalWarningCount) warning\(detail.totalWarningCount == 1 ? "" : "s")"
        }
        return detail.diagnosticStatus(for: liveRun.state)
    }

    private var diagnosticsTint: Color {
        guard let detail else { return .secondary }
        if detail.totalErrorCount > 0 || detail.totalTestFailureCount > 0 { return BeaconTheme.failed }
        if detail.totalWarningCount > 0 { return BeaconTheme.queued }
        return liveRun.state == .succeeded ? BeaconTheme.succeeded : .secondary
    }

    @ViewBuilder
    private func detailBody(_ detail: BuildRunDetail) -> some View {
        let summary = detail.rawSummary?.trimmingCharacters(in: .whitespacesAndNewlines)
        if detail.actions.isEmpty && detail.issues.isEmpty && detail.testFailures.isEmpty && summary?.isEmpty != false {
            emptyDetailCard
        }

        if !detail.actions.isEmpty {
            BuildActionTimelineCard(
                actions: detail.actions,
                source: detail.source,
                liveTick: liveTick,
                fixedNow: fixedNow,
                onOpenURL: { openURL($0) }
            )
        }

        if !detail.errorIssues.isEmpty || !detail.testFailures.isEmpty {
            BuildDiagnosticsSectionCard(
                title: "ERRORS & TEST FAILURES",
                accent: BeaconTheme.failed,
                issues: detail.errorIssues,
                testFailures: detail.testFailures
            )
        }

        if !detail.warningIssues.isEmpty {
            BuildDiagnosticsSectionCard(
                title: "WARNINGS",
                accent: BeaconTheme.queued,
                issues: Array(detail.warningIssues.prefix(8)),
                testFailures: []
            )
        }

        if let raw = summary, !raw.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("OUTPUT SUMMARY")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                Text(raw)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75))
            }
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text("Loading build actions, steps, and diagnostics…")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75))
    }

    private var emptyDetailCard: some View {
        Text("No detailed action breakdown is available yet. Use Open to inspect the full cloud report in your browser.")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75))
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(BeaconTheme.queued)
            Text(text).font(.system(size: 11.5)).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(10)
        .background(BeaconTheme.queued.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func metricCell(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(tint).lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    private var dividerLine: some View {
        Rectangle().fill(BeaconTheme.hairline(for: colorScheme)).frame(width: 1, height: 32)
    }

    private func copyBuildSummary() {
        let text = detail?.formattedSummary(for: liveRun, now: fixedNow ?? Date())
            ?? "\(liveRun.projectName) · \(liveRun.workflowName) [\(liveRun.state.label)]"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copiedSummary = true
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            copiedSummary = false
        }
    }
}
