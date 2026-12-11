import BuildBeaconCore
import SwiftUI

/// Navigation destination inside BuildBeacon's single-column Editorial Main Window.
enum MainWindowSelection: Hashable {
    case overview
    case active
    case failed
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
                case .overview, .project, .build: return .all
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
        case .overview, .project, .build:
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
            } else {
                editorialOverview
            }
        }
        .frame(minWidth: 540, minHeight: 460)
        .background(BeaconTheme.canvasBackground(for: colorScheme))
        .pinnedWindowLevel(store.preferences.isWindowPinned)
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

    private var filterSegments: [EditorialSegmentItem<FilterTab>] {
        [
            EditorialSegmentItem(value: .all, title: "All"),
            EditorialSegmentItem(
                value: .active,
                title: "Active",
                count: store.summary.activeCount,
                dotTint: BeaconTheme.running
            ),
            EditorialSegmentItem(
                value: .failed,
                title: "Failed",
                count: store.summary.failedLatestProjects,
                dotTint: BeaconTheme.failed
            )
        ]
    }

    private var topControlBar: some View {
        HStack(spacing: 8) {
            WallboardStatusSummary(
                summary: store.summary,
                isAnimating: liveTick && fixedNow == nil && store.summary.activeCount > 0
            )
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 6)

            EditorialSegmentedControl(
                items: filterSegments,
                selection: activeTabBinding
            )
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 6)

            HStack(spacing: 4) {
                ToolbarRefreshControl(
                    lastUpdated: store.lastUpdated,
                    isRefreshing: store.isRefreshing,
                    liveTick: liveTick,
                    fixedNow: fixedNow,
                    onRefresh: {
                        Task { await store.refresh() }
                    }
                )

                EditorialIconButton(
                    systemName: "magnifyingglass",
                    isActive: isSearchVisible || store.isSearching,
                    helpText: "Search projects and workflows (⌘F)"
                ) {
                    withAnimation(.easeOut(duration: 0.15)) {
                        isSearchVisible.toggle()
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
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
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
        let items = Array(group.builds.prefix(3))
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
}
