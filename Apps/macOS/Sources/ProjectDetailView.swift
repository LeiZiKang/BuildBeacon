import BuildBeaconCore
import SwiftUI

/// Detailed Xcode Cloud Run History view for a single project with health metrics,
/// workflow/state filtering, and chronological run inspection.
struct ProjectDetailView: View {
    let group: ProjectBuildGroup
    @Bindable var store: BuildMonitorStore
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onBackToOverview: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var stateFilter: HistoryStateFilter = .all
    @State private var selectedWorkflow: String = "All Workflows"

    enum HistoryStateFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case active = "Active"
        case failed = "Failed"
        case succeeded = "Succeeded"

        var id: String { rawValue }
    }

    private var allRuns: [CloudBuildRun] {
        store.historyRuns(for: group)
    }

    private var workflowOptions: [String] {
        let names = Array(Set(allRuns.map(\.workflowName))).sorted()
        return ["All Workflows"] + names
    }

    private var filteredRuns: [CloudBuildRun] {
        allRuns.filter { run in
            if selectedWorkflow != "All Workflows" && run.workflowName != selectedWorkflow {
                return false
            }
            switch stateFilter {
            case .all: return true
            case .active: return run.state.isActive
            case .failed: return run.state == .failed
            case .succeeded: return run.state == .succeeded
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroHeader
                metricsStrip
                filterControls

                if let error = store.historyErrors[group.projectID] {
                    historyErrorBanner(error)
                }

                historyTable
            }
            .padding(22)
        }
        .background(BeaconTheme.canvasBackground(for: colorScheme))
        .task(id: group.projectID) {
            await store.loadHistory(for: group)
        }
    }

    private var heroHeader: some View {
        HStack(spacing: 16) {
            ProjectIconView(group: group, size: 54)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) {
                    Text(group.projectName)
                        .font(.system(size: 22, weight: .bold))
                    statusPill
                }

                HStack(spacing: 8) {
                    Label(group.primarySource.displayName, systemImage: "cloud")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.quaternary)
                    Label(group.primaryBranch, systemImage: "arrow.triangle.branch")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                    if let sha = group.latestBuild?.shortSHA {
                        Text(sha)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    Task { await store.loadHistory(for: group, force: true) }
                } label: {
                    if store.isLoadingHistory(for: group.projectID) {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 14, height: 14)
                    } else {
                        Label("Refresh History", systemImage: "arrow.clockwise")
                    }
                }
                .controlSize(.regular)
                .disabled(store.isLoadingHistory(for: group.projectID))

                if let latestURL = allRuns.first?.webURL {
                    Button {
                        openURL(latestURL)
                    } label: {
                        Label("Open Logs", systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }
            }
        }
    }

    private var statusPill: some View {
        let state = group.latestBuild?.state ?? .succeeded
        return BuildStateBadge(state: state)
    }

    private var metricsStrip: some View {
        let rate = ProjectBuildGroup.successRate(for: allRuns)
        let avgDuration = ProjectBuildGroup.averageDuration(for: allRuns, now: fixedNow ?? Date())

        return HStack(spacing: 0) {
            metricCell(
                label: "Success Rate",
                value: rate.map { "\(Int(($0 * 100).rounded()))%" } ?? "—",
                tint: rateTint(rate)
            )
            dividerLine
            metricCell(
                label: "Avg Duration",
                value: avgDuration.map(RelativeBuildTime.formattedDuration) ?? "—",
                tint: .primary
            )
            dividerLine
            metricCell(
                label: "Loaded Runs",
                value: "\(allRuns.count)",
                tint: .primary
            )
            dividerLine
            VStack(alignment: .leading, spacing: 6) {
                Text("Recent Timeline (Oldest → Latest)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                BuildHealthStrip(runs: allRuns, maxBars: 14, barWidth: 6, barHeight: 20)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(BeaconTheme.cardSurface(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 1)
        )
    }

    private func metricCell(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minWidth: 118, alignment: .leading)
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(BeaconTheme.hairline(for: colorScheme))
            .frame(width: 1, height: 36)
    }

    private var filterControls: some View {
        HStack(spacing: 10) {
            Picker("Status", selection: $stateFilter) {
                ForEach(HistoryStateFilter.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 300)

            if workflowOptions.count > 2 {
                Picker("Workflow", selection: $selectedWorkflow) {
                    ForEach(workflowOptions, id: \.self) { wf in
                        Text(wf).tag(wf)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 240)
            }

            Spacer()

            Button {
                onBackToOverview()
            } label: {
                Label("All Projects", systemImage: "square.grid.2x2")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func historyErrorBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(BeaconTheme.queued)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(10)
        .background(BeaconTheme.queued.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var historyTable: some View {
        VStack(spacing: 0) {
            if filteredRuns.isEmpty {
                ContentUnavailableView {
                    Label("No Runs Match Filter", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("Switch the status or workflow filter to inspect earlier Xcode Cloud runs.")
                } actions: {
                    Button("Reset Filters") {
                        stateFilter = .all
                        selectedWorkflow = "All Workflows"
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.vertical, 36)
            } else {
                ForEach(Array(filteredRuns.enumerated()), id: \.element.id) { index, run in
                    HistoryRunRow(
                        build: run,
                        projectName: group.projectName,
                        watchedBy: store.matchingWatches(for: run).map(\.agentLabel),
                        liveTick: liveTick,
                        fixedNow: fixedNow
                    ) { url in
                        openURL(url)
                    }
                    if index < filteredRuns.count - 1 {
                        Rectangle()
                            .fill(BeaconTheme.hairline(for: colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 46)
                    }
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 1))
    }

    private func rateTint(_ rate: Double?) -> Color {
        guard let rate else { return .secondary }
        if rate >= 0.85 { return BeaconTheme.succeeded }
        if rate >= 0.60 { return BeaconTheme.queued }
        return BeaconTheme.failed
    }
}

/// Spacious chronological run row inside ProjectDetailView.
private struct HistoryRunRow: View {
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
                Image(systemName: build.state.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(build.state.tint)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(BeaconTheme.cleanWorkflowName(build.workflowName, projectName: projectName))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if let number = build.buildNumber {
                            Text("#\(number)")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }

                        if let firstAgent = watchedBy.first {
                            Label(firstAgent, systemImage: "cpu")
                                .font(.system(size: 10, weight: .semibold))
                                .lineLimit(1)
                                .foregroundStyle(.purple)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.purple.opacity(0.13), in: Capsule())
                        }
                    }

                    if let message = build.commitMessage, !message.isEmpty {
                        Text(message)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    HStack(spacing: 8) {
                        if let branch = build.branch {
                            Label(branch, systemImage: "arrow.triangle.branch")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                        if let sha = build.shortSHA {
                            Text(sha)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 8) {
                        BuildTimingLabel(
                            build: build,
                            liveTick: liveTick,
                            fixedNow: fixedNow,
                            compact: false
                        )
                        BuildStateBadge(state: build.state, compact: true)
                    }
                    Text(RelativeBuildTime.string(for: build.effectiveStartDate, now: fixedNow ?? Date()))
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHovering ? .primary : .quaternary)
                    .frame(width: 16)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(isHovering ? Color.primary.opacity(0.045) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(build.webURL?.absoluteString ?? "Open build logs")
    }
}
