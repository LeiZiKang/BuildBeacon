import BuildBeaconCore
import SwiftUI

private let fixedPreviewNow = Date(timeIntervalSince1970: 1_765_000_000)

@MainActor
private func previewStore(
    mode: AppDisplayMode = .dockOnly,
    allClear: Bool = false,
    isPinned: Bool = false
) -> BuildMonitorStore {
    let store = allClear
        ? BuildMonitorStore.previewAllClear(now: fixedPreviewNow)
        : BuildMonitorStore.previewActive(now: fixedPreviewNow)
    store.preferences.displayMode = mode
    store.preferences.isWindowPinned = isPinned
    store.lastUpdated = fixedPreviewNow.addingTimeInterval(-42)
    let history = SampleBuildFixtures.projectHistory(now: fixedPreviewNow)
    store.projectHistories["proj-kestrel"] = history
    for (id, diag) in SampleBuildFixtures.failureDiagnosticsMap(for: history, now: fixedPreviewNow) {
        store.diagnosticsByRunID[id] = diag
    }
    return store
}

@MainActor
private func previewUpdater() -> SparkleUpdater {
    SparkleUpdater(isPreview: true)
}

#Preview("Main Window · Active Builds") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(
        store: previewStore(mode: .dockOnly, allClear: false),
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 660, height: 600)
}

#Preview("Main Window · Pinned on Top") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(
        store: previewStore(mode: .dockOnly, allClear: false, isPinned: true),
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 660, height: 600)
}

#Preview("Main Window · All Clear") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(
        store: previewStore(mode: .dockOnly, allClear: true),
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 660, height: 520)
}

#Preview("Main Window · Stale (ASC Auth Expired)") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(
        store: BuildMonitorStore.previewStaleAuthExpired(now: fixedPreviewNow),
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 660, height: 560)
}

#Preview("Main Window · Project Run History") {
    @Previewable @State var selection: MainWindowSelection = .project("proj-kestrel")
    WallboardView(
        store: previewStore(mode: .dockOnly),
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 680, height: 600)
}

#Preview("Project History · Expanded Failure Diagnostics") {
    let store = previewStore(mode: .dockOnly)
    let group = ProjectBuildGroup.group(store.builds).first { $0.projectID == "proj-kestrel" }!
    ProjectDetailView(
        group: group,
        store: store,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        initialExpandedFailureIDs: ["hist-39"],
        onBackToOverview: {}
    )
    .frame(width: 680, height: 740)
}

#Preview("Dock Icon · All Live States") {
    @Previewable @State var isAnimating = false
    VStack(spacing: 22) {
        HStack(spacing: 26) {
            dockIconTile(label: "3 Running", state: .active(count: 3), isAnimating: isAnimating)
            dockIconTile(label: "1 Running", state: .active(count: 1), isAnimating: isAnimating)
            dockIconTile(label: "All Passed", state: .succeeded, isAnimating: isAnimating)
            dockIconTile(label: "Build Failed", state: .failed(count: 1), isAnimating: isAnimating)
            dockIconTile(label: "Stale / Auth", state: .stale, isAnimating: isAnimating)
            dockIconTile(label: "Idle", state: .idle, isAnimating: isAnimating)
        }

        Toggle("Animate Active Loading Ring", isOn: $isAnimating)
            .toggleStyle(.switch)
            .font(.system(size: 12, weight: .medium))
    }
    .padding(28)
    .background(Color(red: 0.095, green: 0.098, blue: 0.106))
}

private func dockIconTile(label: String, state: DockIconState, isAnimating: Bool) -> some View {
    VStack(spacing: 10) {
        LiveStatusIconView(state: state, size: 78, isAnimating: isAnimating)
            .shadow(color: .black.opacity(0.42), radius: 10, y: 4)
        Text(label)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}

#Preview("Popover · Active Builds") {
    MenuBarPopoverView(
        store: previewStore(mode: .dockAndMenuBar),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenMainWindow: {},
        onSelectProject: { _ in },
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
}

#Preview("Settings · ASC API & Discovered Projects") {
    SettingsView(
        store: previewStore(mode: .dockOnly),
        updater: previewUpdater(),
        launchAtLogin: .preview(status: .enabled),
        initialTab: .asc
    )
}

#Preview("Settings · General & Display Mode") {
    SettingsView(
        store: previewStore(mode: .dockOnly),
        updater: previewUpdater(),
        launchAtLogin: .preview(status: .enabled),
        initialTab: .general
    )
}

#Preview("Settings · GitHub Actions Repositories") {
    let store = previewStore(mode: .dockOnly)
    store.preferences.githubActionsRepos = ["kestrel-lab/atelier-web", "kestrel-lab/docs-site"]
    return SettingsView(
        store: store,
        updater: previewUpdater(),
        launchAtLogin: .preview(status: .enabled),
        initialTab: .github
    )
}

#Preview("Main Window · Xcode Cloud + GitHub Actions") {
    @Previewable @State var selection: MainWindowSelection = .overview
    let store = previewStore(mode: .dockOnly, allClear: false)
    let ghaRun = SampleBuildFixtures.githubActionsDemoRun(now: fixedPreviewNow)
    store.builds.insert(ghaRun, at: 0)
    store.projectFreshness[ghaRun.projectID] = ProjectFreshness(
        projectID: ghaRun.projectID,
        lastCheckedAt: fixedPreviewNow.addingTimeInterval(-12),
        source: .githubActions
    )
    return WallboardView(
        store: store,
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 660, height: 620)
}

#Preview("Compute Budget · Visual Chart Popover") {
    ComputeBudgetPopoverContent(
        budget: SampleBuildFixtures.computeBudgetSnapshot(budgetHours: 25, resetDay: 27, now: fixedPreviewNow),
        isRefreshing: false,
        onRefresh: {},
        onCalibrate: { _ in nil },
        onResetCalibration: {},
        onOpenSettings: {},
        onDismiss: {}
    )
}

@MainActor
private func filteredPreviewStore() -> BuildMonitorStore {
    let store = previewStore(mode: .dockAndMenuBar)
    store.preferences.menuBarPopoverHeight = 540
    store.preferences.showComputeBudget = true
    let run = CloudBuildRun(
        id: "gha-42", projectID: "gha:example/kestrel", projectName: "Kestrel Notes",
        workflowName: "Publish docs", buildNumber: 42, state: .running, branch: "main",
        createdAt: fixedPreviewNow.addingTimeInterval(-90), source: .githubActions
    )
    store.builds.append(run)
    store.projectFreshness[run.projectID] = ProjectFreshness(
        projectID: run.projectID, lastCheckedAt: fixedPreviewNow.addingTimeInterval(-12), source: run.source
    )
    store.setProjectFilter(["proj-kestrel", run.projectID])
    return store
}

#Preview("Main Window · Filtered by Project") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(store: filteredPreviewStore(), selection: $selection, liveTick: false,
                  fixedNow: fixedPreviewNow, onOpenSettings: {})
        .frame(width: 540, height: 600)
        .environment(\.colorScheme, .light)
}

#Preview("Main Window · Filtered by Project · Dark") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(store: filteredPreviewStore(), selection: $selection, liveTick: false,
                  fixedNow: fixedPreviewNow, onOpenSettings: {})
        .frame(width: 660, height: 600)
        .environment(\.colorScheme, .dark)
}

#Preview("Popover · Project Filter Tray") {
    MenuBarPopoverView(store: filteredPreviewStore(), liveTick: false, fixedNow: fixedPreviewNow,
                       onOpenMainWindow: {}, onOpenSettings: {}, isTrayExpanded: true)
}

#Preview("Popover · Filter Tray at Minimum Height") {
    let store = filteredPreviewStore()
    store.preferences.menuBarPopoverHeight = MonitorPreferences.minMenuBarPopoverHeight
    store.filter = .failed
    store.lastError = "One repository could not be refreshed."
    return MenuBarPopoverView(store: store, liveTick: false, fixedNow: fixedPreviewNow,
                              onOpenMainWindow: {}, onOpenSettings: {}, isTrayExpanded: true)
}

#Preview("Project Picker · Search and Multi-Select") {
    let store = filteredPreviewStore()
    store.builds.append(contentsOf: (1...10).map { index in
        CloudBuildRun(id: "sample-\(index)", projectID: "demo-\(index)", projectName: "Demo \(index)",
                      workflowName: "Archive", state: .succeeded,
                      createdAt: fixedPreviewNow.addingTimeInterval(-6000), source: .appStoreConnect)
    })
    return ProjectFilterPopover(store: store)
}
