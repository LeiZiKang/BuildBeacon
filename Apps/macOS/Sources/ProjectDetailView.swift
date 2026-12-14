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
    var onSelectBuild: ((CloudBuildRun) -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var stateFilter: HistoryStateFilter = .all
    @State private var selectedWorkflow: String = "All Workflows"
    @State private var expandedFailureIDs: Set<String>

    init(
        group: ProjectBuildGroup,
        store: BuildMonitorStore,
        liveTick: Bool = true,
        fixedNow: Date? = nil,
        initialExpandedFailureIDs: Set<String> = [],
        onBackToOverview: @escaping () -> Void,
        onSelectBuild: ((CloudBuildRun) -> Void)? = nil
    ) {
        self.group = group
        self.store = store
        self.liveTick = liveTick
        self.fixedNow = fixedNow
        self._expandedFailureIDs = State(initialValue: initialExpandedFailureIDs)
        self.onBackToOverview = onBackToOverview
        self.onSelectBuild = onSelectBuild
    }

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
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button(action: onBackToOverview) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text("All Projects")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    Task { await store.loadHistory(for: group, force: true) }
                } label: {
                    if store.isLoadingHistory(for: group.projectID) {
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
                .disabled(store.isLoadingHistory(for: group.projectID))

                EditorialIconButton(
                    systemName: store.preferences.isWindowPinned ? "pin.fill" : "pin",
                    isActive: store.preferences.isWindowPinned,
                    activeTint: BeaconTheme.running,
                    helpText: store.preferences.isWindowPinned
                        ? "Unpin Window (⇧⌘P)"
                        : "Pin Window on Top (⇧⌘P)"
                ) {
                    var updated = store.preferences
                    updated.isWindowPinned.toggle()
                    store.savePreferences(updated)
                }

                if let latestURL = allRuns.first?.webURL {
                    Button {
                        openURL(latestURL)
                    } label: {
                        Label("Open Logs", systemImage: "arrow.up.right")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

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
        }
        .background(BeaconTheme.canvasBackground(for: colorScheme))
        .onChange(of: workflowOptions) { if !workflowOptions.contains(selectedWorkflow) { selectedWorkflow = "All Workflows" } }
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
                    HStack(spacing: 5) {
                        ProviderSourceBadge(source: group.primarySource, size: 15)
                        Text(group.primarySource.displayName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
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
                    if let freshness = store.freshness(for: group.projectID) {
                        Text("·")
                            .foregroundStyle(.quaternary)
                        ProjectFreshnessLabel(
                            freshness: freshness,
                            liveTick: liveTick,
                            fixedNow: fixedNow
                        )
                    }
                }
            }

            Spacer()
        }
    }

    @ViewBuilder
    private var statusPill: some View {
        if let freshness = store.freshness(for: group.projectID), let reason = freshness.staleReason {
            HStack(spacing: 4) {
                Image(systemName: reason == .authExpired ? "key.slash.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 10, weight: .bold))
                Text(reason.badgeLabel)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(BeaconTheme.queued)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(BeaconTheme.queued.opacity(0.14), in: Capsule())
        } else {
            let state = group.latestBuild?.state ?? .succeeded
            BuildStateBadge(state: state)
        }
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
                HStack(spacing: 6) {
                    Text("Recent Runs")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("Oldest → Latest")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                BuildHealthStrip(runs: allRuns, maxBars: 14, barWidth: 6, barHeight: 20)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(BeaconTheme.cardSurface(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75)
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
            EditorialSegmentedControl(
                items: [
                    EditorialSegmentItem(value: HistoryStateFilter.all, title: "All"),
                    EditorialSegmentItem(value: HistoryStateFilter.active, title: "Active"),
                    EditorialSegmentItem(value: HistoryStateFilter.failed, title: "Failed"),
                    EditorialSegmentItem(value: HistoryStateFilter.succeeded, title: "Succeeded")
                ],
                selection: $stateFilter
            )

            if workflowOptions.count > 2 {
                Picker("Workflow", selection: $selectedWorkflow) {
                    ForEach(workflowOptions, id: \.self) { wf in
                        Text(wf).tag(wf)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
                .frame(maxWidth: 230)
            }

            Spacer()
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
                    Text("Switch the status or workflow filter to inspect earlier builds.")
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
                        diagnostics: store.diagnostics(for: run.id),
                        isLoadingDiagnostics: store.isLoadingDiagnostics(for: run.id),
                        isExpanded: expandedFailureIDs.contains(run.id),
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        onInspect: onSelectBuild.map { handler in { handler(run) } },
                        onToggleExpand: (onSelectBuild == nil && run.state == .failed) ? { toggleFailureExpansion(for: run) } : nil,
                        onRefreshDiagnostics: run.state == .failed ? { refreshDiagnostics(for: run) } : nil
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
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BeaconTheme.cardSurface(for: colorScheme)))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75))
    }

    private func toggleFailureExpansion(for run: CloudBuildRun) {
        withAnimation(.easeOut(duration: 0.16)) {
            if expandedFailureIDs.contains(run.id) {
                expandedFailureIDs.remove(run.id)
            } else {
                expandedFailureIDs.insert(run.id)
            }
        }
        if expandedFailureIDs.contains(run.id) {
            Task { await store.loadDiagnostics(for: run) }
        }
    }

    private func refreshDiagnostics(for run: CloudBuildRun) {
        Task { await store.loadDiagnostics(for: run, force: true) }
    }

    private func rateTint(_ rate: Double?) -> Color {
        guard let rate else { return .secondary }
        if rate >= 0.85 { return BeaconTheme.succeeded }
        if rate >= 0.60 { return BeaconTheme.queued }
        return BeaconTheme.failed
    }
}
