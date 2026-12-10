import BuildBeaconCore
import SwiftUI

private let fixedPreviewNow = Date(timeIntervalSince1970: 1_765_000_000)

@MainActor
private func previewStore(
    mode: AppDisplayMode = .dockAndMenuBar,
    allClear: Bool = false
) -> BuildMonitorStore {
    let store = allClear
        ? BuildMonitorStore.previewAllClear(now: fixedPreviewNow)
        : BuildMonitorStore.previewActive(now: fixedPreviewNow)
    store.preferences.displayMode = mode
    store.lastUpdated = fixedPreviewNow
    store.projectHistories["proj-kestrel"] = SampleBuildFixtures.projectHistory(now: fixedPreviewNow)
    return store
}

@MainActor
private func previewUpdater() -> SparkleUpdater {
    SparkleUpdater(isPreview: true)
}

#Preview("Main Window · Overview Grid") {
    @Previewable @State var selection: MainWindowSelection = .overview
    WallboardView(
        store: previewStore(mode: .dockOnly),
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 1040, height: 660)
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
    .frame(width: 1040, height: 660)
}

#Preview("Main Window · Search Filtered") {
    @Previewable @State var selection: MainWindowSelection = .overview
    let store = previewStore(mode: .dockOnly)
    store.searchQuery = "Kestrel"
    return WallboardView(
        store: store,
        selection: $selection,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {},
        onCheckForUpdates: {}
    )
    .frame(width: 1040, height: 660)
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

#Preview("Settings · Updates (Sparkle)") {
    SettingsView(
        store: previewStore(mode: .dockOnly),
        updater: previewUpdater(),
        launchAtLogin: .preview(status: .enabled),
        initialTab: .updates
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

#Preview("Settings · Launch at Login Approval") {
    SettingsView(
        store: previewStore(mode: .dockOnly),
        updater: previewUpdater(),
        launchAtLogin: .preview(status: .requiresApproval),
        initialTab: .general
    )
}
