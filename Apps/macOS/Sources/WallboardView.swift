import BuildBeaconCore
import SwiftUI

/// Navigation destination inside BuildBeacon's single-column Editorial Main Window.
enum MainWindowSelection: Hashable {
    case overview
    case project(String)
    case build(CloudBuildRun, returnToProjectID: String?)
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

    private var selectedID: String? {
        switch selection {
        case .project(let id): return id
        case .build(let run, _): return run.projectID
        case .overview: return nil
        }
    }

    private var visibleGroups: [ProjectBuildGroup] { store.projectGroups }

    private var selectedProjectGroup: ProjectBuildGroup? {
        guard case .project(let id) = selection else { return nil }
        return store.availableProjects.first { $0.projectID == id }
    }

    var body: some View {
        Group {
            if case .build(let run, let returnProjectID) = selection {
                BuildDetailView(
                    run: run,
                    store: store,
                    backLabel: returnProjectID != nil ? run.projectName : "All Projects",
                    liveTick: liveTick,
                    fixedNow: fixedNow,
                    onBack: {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = returnProjectID.map(MainWindowSelection.project) ?? .overview
                        }
                    },
                    onOpenProjectHistory: returnProjectID == nil ? {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = .project(run.projectID)
                        }
                    } : nil
                )
            } else if let projectGroup = selectedProjectGroup {
                ProjectDetailView(
                    group: projectGroup,
                    store: store,
                    liveTick: liveTick,
                    fixedNow: fixedNow,
                    onBackToOverview: {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = .overview
                        }
                    },
                    onSelectBuild: { run in
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = .build(run, returnToProjectID: projectGroup.projectID)
                        }
                    }
                )
                .id(projectGroup.id)
            } else {
                editorialOverview
            }
        }
        .onChange(of: selectedID.map { id in store.builds.contains { $0.projectID == id } }, initial: true) {
            if let id = selectedID, !store.builds.contains(where: { $0.projectID == id }) {
                selection = .overview
            }
        }
        .frame(minWidth: 540, minHeight: 460)
        .background(BeaconTheme.canvasBackground(for: colorScheme))
        .pinnedWindowLevel(store.preferences.isWindowPinned)
    }

    private var editorialOverview: some View {
        VStack(spacing: 0) {
            topControlBar

            if store.isFilteringProjects {
                ProjectFilterChips(store: store)
            }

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
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(visibleGroups) { group in
                            projectSection(group)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 20)
                }
            }

            if let error = store.lastError {
                WallboardErrorBar(
                    message: error,
                    isAuthExpired: store.hasAuthExpired,
                    onOpenSettings: onOpenSettings
                )
            }

            if store.preferences.showComputeBudget,
               store.hasASCCredentials,
               let budget = store.computeBudget {
                ComputeBudgetStrip(
                    budget: budget,
                    isRefreshing: store.isRefreshingBudget,
                    compact: false,
                    onRefresh: { Task { await store.refreshComputeBudget(force: true) } },
                    onCalibrate: { store.calibrateComputeBudget(realUsedInput: $0) },
                    onResetCalibration: { store.resetComputeCalibration() },
                    onOpenSettings: onOpenSettings
                )
            }
        }
    }

    private var topControlBar: some View {
        ViewThatFits(in: .horizontal) {
            toolbar(compact: false)
            toolbar(compact: true)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }

    private func toolbar(compact: Bool) -> some View {
        HStack(spacing: 4) {
            if compact {
                HeaderFreshnessMark(summary: store.listSummary, fallbackState: headerState)
                    .help(store.listSummary.headline)
            } else {
                WallboardStatusSummary(
                    summary: store.listSummary,
                    isAnimating: liveTick && fixedNow == nil && store.listSummary.activeCount > 0
                )
                .fixedSize()
            }
            Spacer(minLength: 0)
            BuildFilterSegments(store: store, compact: compact)
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                if compact {
                    EditorialIconButton(systemName: "arrow.clockwise", helpText: "Refresh now (⌘R)") {
                        Task { await store.refresh() }
                    }
                    .disabled(store.isRefreshing)
                } else {
                    ToolbarRefreshControl(
                        lastUpdated: store.lastUpdated,
                        isRefreshing: store.isRefreshing,
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        onRefresh: { Task { await store.refresh() } }
                    )
                }

                ProjectFilterButton(store: store)
                EditorialIconButton(
                    systemName: "magnifyingglass",
                    isActive: isSearchVisible || store.isSearching,
                    helpText: "Search projects and workflows (⌘F)"
                ) {
                    withAnimation(.easeOut(duration: 0.15)) {
                        isSearchVisible = !(isSearchVisible || store.isSearching)
                        if isSearchVisible {
                            isSearchFocused = true
                        } else {
                            store.searchQuery = ""
                        }
                    }
                }
                .keyboardShortcut("f", modifiers: .command)

                EditorialIconButton(
                    systemName: store.preferences.isWindowPinned ? "pin.fill" : "pin",
                    isActive: store.preferences.isWindowPinned,
                    activeTint: BeaconTheme.running,
                    helpText: store.preferences.isWindowPinned
                        ? "Unpin Window (⇧⌘P)"
                        : "Pin Window on Top (⇧⌘P)",
                    action: togglePinWindow
                )

                EditorialIconButton(
                    systemName: "gearshape",
                    helpText: "Open Settings (⌘,)",
                    action: onOpenSettings
                )
            }
        }
    }

    private var headerState: BuildState {
        if store.listSummary.runningCount > 0 { return .running }
        if store.listSummary.queuedCount > 0 { return .queued }
        return store.listSummary.failedLatestProjects > 0 ? .failed : .succeeded
    }

    private func togglePinWindow() {
        var updated = store.preferences
        updated.isWindowPinned.toggle()
        store.savePreferences(updated)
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
        let items = group.builds
        let freshness = store.freshness(for: group.projectID)
        let isStale = freshness?.isStale == true
        return VStack(alignment: .leading, spacing: 7) {
            ProjectSectionHeader(
                group: group,
                freshness: freshness,
                liveTick: liveTick,
                fixedNow: fixedNow
            ) {
                withAnimation(.easeOut(duration: 0.15)) {
                    selection = .project(group.projectID)
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, build in
                    BuildRowView(
                        build: build,
                        projectName: group.projectName,
                        watchedBy: store.matchingWatches(for: build).map(\.agentLabel),
                        isStale: isStale,
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        showTimestamp: true,
                        onInspect: {
                            withAnimation(.easeOut(duration: 0.15)) {
                                selection = .build(build, returnToProjectID: nil)
                            }
                        },
                        onOpen: { url in openURL(url) }
                    )
                    if idx < items.count - 1 {
                        Rectangle()
                            .fill(BeaconTheme.hairline(for: colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 40)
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
        if store.hasFilters {
            ContentUnavailableView {
                Label("No Matching Builds", systemImage: "line.3.horizontal.decrease")
            } actions: {
                if store.isFilteringProjects {
                    Button("Clear Project Filter", action: store.clearProjectFilter)
                }
                if store.isSearching || store.filter != .all {
                    Button("Show All", action: store.showAllBuilds)
                        .buttonStyle(.borderedProminent)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                Label("No Builds Tracked", systemImage: "cloud")
            } description: {
                Text("Configure Xcode Cloud or GitHub Actions in Settings.")
            } actions: {
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
