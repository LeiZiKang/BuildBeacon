import BuildBeaconCore
import SwiftUI

/// Sidebar destination inside BuildBeacon's native 2-column macOS Main Window.
enum MainWindowSelection: Hashable {
    case overview
    case active
    case failed
    case project(String)
}

/// Flagship macOS Main Window pairing a clean project sidebar with a Mission Control
/// hero header, adaptive project cards, and full per-project Xcode Cloud Run History.
struct WallboardView: View {
    @Bindable var store: BuildMonitorStore
    @Binding var selection: MainWindowSelection
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpenSettings: () -> Void
    var onCheckForUpdates: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme

    private let columns = [
        GridItem(.adaptive(minimum: 340, maximum: 500), spacing: 16, alignment: .top)
    ]

    private var allProjectGroups: [ProjectBuildGroup] {
        ProjectBuildGroup.group(store.builds)
    }

    private var sidebarProjects: [ProjectBuildGroup] {
        guard store.isSearching else { return allProjectGroups }
        return allProjectGroups.filter { group in
            group.builds.contains { build in
                build.matchesSearch(store.searchQuery, watchedBy: store.matchingWatches(for: build).map(\.agentLabel))
            }
        }
    }

    private var overviewGroups: [ProjectBuildGroup] {
        let base: [CloudBuildRun]
        switch selection {
        case .active:
            base = store.builds.filter(\.state.isActive)
        case .failed:
            base = store.builds.filter { $0.state == .failed }
        case .overview, .project:
            base = store.builds
        }
        let searched = store.isSearching
            ? base.filter { $0.matchesSearch(store.searchQuery, watchedBy: store.matchingWatches(for: $0).map(\.agentLabel)) }
            : base
        return ProjectBuildGroup.group(searched)
    }

    private var selectedProjectGroup: ProjectBuildGroup? {
        guard case .project(let id) = selection else { return nil }
        return allProjectGroups.first { $0.projectID == id }
    }

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 205, ideal: 230, max: 275)
        } detail: {
            detailContent
        }
        .frame(minWidth: 860, minHeight: 540)
        .searchable(
            text: $store.searchQuery,
            placement: .toolbar,
            prompt: "Search projects"
        )
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ToolbarRefreshControl(
                    lastUpdated: store.lastUpdated,
                    isRefreshing: store.isRefreshing,
                    liveTick: liveTick,
                    fixedNow: fixedNow,
                    onRefresh: {
                        Task { await store.refresh() }
                    }
                )

                Button(action: onOpenSettings) {
                    Label("Settings", systemImage: "gearshape")
                }
                .help("Open BuildBeacon Settings (⌘,)")
            }
        }
    }

    private var sidebarContent: some View {
        List(selection: $selection) {
            Section("Monitor") {
                sidebarNavRow(
                    title: "Overview",
                    symbol: "square.grid.2x2",
                    badgeCount: allProjectGroups.count,
                    badgeTint: .secondary
                )
                .tag(MainWindowSelection.overview)

                sidebarNavRow(
                    title: "Active Builds",
                    symbol: "bolt.circle",
                    badgeCount: store.summary.activeCount,
                    badgeTint: BeaconTheme.running
                )
                .tag(MainWindowSelection.active)

                sidebarNavRow(
                    title: "Needs Attention",
                    symbol: "exclamationmark.octagon",
                    badgeCount: store.summary.failedLatestProjects,
                    badgeTint: BeaconTheme.failed
                )
                .tag(MainWindowSelection.failed)
            }

            Section("Projects") {
                ForEach(sidebarProjects) { group in
                    HStack(spacing: 9) {
                        ProjectIconView(group: group, size: 22)
                        Text(group.projectName)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if group.activeCount > 0 {
                            Text("\(group.activeCount)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(BeaconTheme.running, in: Capsule())
                        } else if let latest = group.latestBuild {
                            Circle()
                                .fill(latest.state.tint)
                                .frame(width: 7, height: 7)
                        }
                    }
                    .padding(.vertical, 2)
                    .tag(MainWindowSelection.project(group.projectID))
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func sidebarNavRow(
        title: String,
        symbol: String,
        badgeCount: Int,
        badgeTint: Color
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(badgeCount > 0 ? badgeTint : .secondary)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Spacer()
            if badgeCount > 0 {
                Text("\(badgeCount)")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(badgeTint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(badgeTint.opacity(0.15), in: Capsule())
            }
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        if let projectGroup = selectedProjectGroup {
            ProjectDetailView(
                group: projectGroup,
                store: store,
                liveTick: liveTick,
                fixedNow: fixedNow,
                onBackToOverview: { selection = .overview }
            )
        } else {
            VStack(spacing: 0) {
                HeroTelemetryHeader(
                    summary: store.summary,
                    selection: selection,
                    isSearching: store.isSearching,
                    visibleProjectCount: overviewGroups.count,
                    liveTick: liveTick,
                    onSelect: { target in
                        withAnimation(.easeOut(duration: 0.16)) {
                            selection = target
                        }
                    }
                )

                if overviewGroups.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                            ForEach(overviewGroups) { group in
                                ProjectCardView(
                                    group: group,
                                    watchedLabels: { store.matchingWatches(for: $0).map(\.agentLabel) },
                                    liveTick: liveTick,
                                    fixedNow: fixedNow,
                                    onSelectProject: {
                                        withAnimation(.easeOut(duration: 0.16)) {
                                            selection = .project(group.projectID)
                                        }
                                    },
                                    onOpenURL: { url in openURL(url) }
                                )
                            }
                        }
                        .padding(20)
                    }
                }

                if let error = store.lastError {
                    errorBar(error)
                }
            }
            .background(BeaconTheme.canvasBackground(for: colorScheme))
        }
    }

    @ViewBuilder
    private var emptyStateView: some View {
        if store.isSearching {
            ContentUnavailableView {
                Label("No Matching Projects", systemImage: "magnifyingglass")
            } description: {
                Text("No project blocks match \"\(store.searchQuery)\".")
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
                Text("No builds currently match this view. Switch to Overview to browse every tracked project.")
            } actions: {
                Button("Show Overview") {
                    selection = .overview
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                Label("No Builds Tracked", systemImage: "cloud")
            } description: {
                Text("Connect a read-only App Store Connect key or enable GitHub CLI mode in Settings to monitor all Xcode Cloud projects.")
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
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(BeaconTheme.queued.opacity(0.09))
    }
}
