import BuildBeaconCore
import SwiftUI

/// Navigation destination inside BuildBeacon's single-column Editorial Main Window.
enum MainWindowSelection: Hashable {
    case overview
    case active
    case failed
    case project(String)
}

/// Restrained, Linear/Things-inspired single-column macOS window for BuildBeacon.
/// Zero sidebar clutter, zero neon borders, and Display Mode strictly lives in Settings.
struct WallboardView: View {
    @Bindable var store: BuildMonitorStore
    @Binding var selection: MainWindowSelection
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpenSettings: () -> Void
    var onCheckForUpdates: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var isSearchVisible = false
    @FocusState private var isSearchFocused: Bool

    private enum FilterTab: Hashable {
        case all
        case active
        case failed
    }

    private var activeTabBinding: Binding<FilterTab> {
        Binding(
            get: {
                switch selection {
                case .active: return .active
                case .failed: return .failed
                case .overview, .project: return .all
                }
            },
            set: { newTab in
                withAnimation(.easeOut(duration: 0.14)) {
                    switch newTab {
                    case .all: selection = .overview
                    case .active: selection = .active
                    case .failed: selection = .failed
                    }
                }
            }
        )
    }

    private var allProjectGroups: [ProjectBuildGroup] {
        ProjectBuildGroup.group(store.builds)
    }

    private var visibleGroups: [ProjectBuildGroup] {
        let base: [CloudBuildRun]
        switch selection {
        case .active:
            base = store.builds.filter(\.state.isActive)
        case .failed:
            base = store.builds.filter { $0.state == .failed }
        case .overview, .project:
            base = store.builds
        }
        let filtered = store.isSearching
            ? base.filter { $0.matchesSearch(store.searchQuery, watchedBy: store.matchingWatches(for: $0).map(\.agentLabel)) }
            : base
        return ProjectBuildGroup.group(filtered)
    }

    private var selectedProjectGroup: ProjectBuildGroup? {
        guard case .project(let id) = selection else { return nil }
        return allProjectGroups.first { $0.projectID == id }
    }

    var body: some View {
        Group {
            if let projectGroup = selectedProjectGroup {
                ProjectDetailView(
                    group: projectGroup,
                    store: store,
                    liveTick: liveTick,
                    fixedNow: fixedNow,
                    onBackToOverview: {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = .overview
                        }
                    }
                )
            } else {
                editorialOverview
            }
        }
        .frame(minWidth: 540, minHeight: 460)
        .background(BeaconTheme.canvasBackground(for: colorScheme))
    }

    private var editorialOverview: some View {
        VStack(spacing: 0) {
            topControlBar

            if isSearchVisible || store.isSearching {
                inlineSearchBar
            }

            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

            if visibleGroups.isEmpty {
                emptyStateView
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(visibleGroups) { group in
                            projectSection(group)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 20)
                }
            }

            if let error = store.lastError {
                errorBar(error)
            }
        }
    }

    private var topControlBar: some View {
        HStack(spacing: 12) {
            statusSummaryLabel

            Spacer(minLength: 8)

            Picker("Filter", selection: activeTabBinding) {
                Text("All").tag(FilterTab.all)
                Text(store.summary.activeCount > 0 ? "Active (\(store.summary.activeCount))" : "Active")
                    .tag(FilterTab.active)
                Text(store.summary.failedLatestProjects > 0 ? "Failed (\(store.summary.failedLatestProjects))" : "Failed")
                    .tag(FilterTab.failed)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .frame(maxWidth: 215)

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                ToolbarRefreshControl(
                    lastUpdated: store.lastUpdated,
                    isRefreshing: store.isRefreshing,
                    liveTick: liveTick,
                    fixedNow: fixedNow,
                    onRefresh: {
                        Task { await store.refresh() }
                    }
                )

                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        isSearchVisible.toggle()
                        if isSearchVisible {
                            isSearchFocused = true
                        } else {
                            store.searchQuery = ""
                        }
                    }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSearchVisible || store.isSearching ? .primary : .secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("f", modifiers: .command)
                .help("Search projects and workflows (⌘F)")

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help("Open Settings (⌘,)")
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 13)
    }

    private var statusSummaryLabel: some View {
        HStack(spacing: 8) {
            MinimalStatusMark(
                state: headerStatusState,
                isAnimating: liveTick && fixedNow == nil && store.summary.activeCount > 0
            )
            Text(headerStatusTitle)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.primary)
                .monospacedDigit()
        }
    }

    private var headerStatusState: BuildState {
        if store.summary.runningCount > 0 { return .running }
        if store.summary.queuedCount > 0 { return .queued }
        if store.summary.failedLatestProjects > 0 { return .failed }
        return .succeeded
    }

    private var headerStatusTitle: String {
        if store.summary.activeCount > 0 {
            return "\(store.summary.activeCount) running"
        }
        if store.summary.failedLatestProjects > 0 {
            return "\(store.summary.failedLatestProjects) failed"
        }
        return store.summary.totalProjects > 0 ? "All clear" : "Idle"
    }

    private var inlineSearchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
            TextField("Filter projects, branches, or workflows…", text: $store.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .focused($isSearchFocused)
            if !store.searchQuery.isEmpty {
                Button {
                    store.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(BeaconTheme.cardSurface(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75)
        )
        .padding(.horizontal, 22)
        .padding(.bottom, 12)
    }

    private func projectSection(_ group: ProjectBuildGroup) -> some View {
        let items = Array(group.builds.prefix(3))
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) {
                    selection = .project(group.projectID)
                }
            } label: {
                HStack(spacing: 8) {
                    ProjectIconView(group: group, size: 18)
                    Text(group.projectName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary.opacity(0.92))
                    Text(group.primaryBranch)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    Spacer()
                    Text("History")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.quaternary)
                }
                .padding(.horizontal, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Inspect Xcode Cloud run history for \(group.projectName)")

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, build in
                    BuildRowView(
                        build: build,
                        projectName: group.projectName,
                        watchedBy: store.matchingWatches(for: build).map(\.agentLabel),
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        showTimestamp: true,
                        onOpen: { url in openURL(url) }
                    )
                    if idx < items.count - 1 {
                        Rectangle()
                            .fill(BeaconTheme.hairline(for: colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 38)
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

    @ViewBuilder
    private var emptyStateView: some View {
        if store.isSearching {
            ContentUnavailableView {
                Label("No Matching Projects", systemImage: "magnifyingglass")
            } description: {
                Text("No projects match \"\(store.searchQuery)\".")
            } actions: {
                Button("Clear Search") {
                    store.searchQuery = ""
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if !store.builds.isEmpty {
            ContentUnavailableView {
                Label("All Clear", systemImage: "checkmark.circle.fill")
            } description: {
                Text("No builds currently match this filter.")
            } actions: {
                Button("Show All") {
                    selection = .overview
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                Label("No Builds Tracked", systemImage: "cloud")
            } description: {
                Text("Connect a read-only App Store Connect key or enable GitHub CLI mode in Settings.")
            } actions: {
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func errorBar(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(BeaconTheme.queued)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 8)
        .background(BeaconTheme.queued.opacity(0.09))
    }
}
