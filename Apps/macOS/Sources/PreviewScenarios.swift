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
    return store
}

#Preview("Main Window · Active Builds") {
    WallboardView(
        store: previewStore(mode: .dockAndMenuBar),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {}
    )
    .frame(width: 900, height: 580)
}

#Preview("Main Window · Dock Only") {
    WallboardView(
        store: previewStore(mode: .dockOnly),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {}
    )
    .frame(width: 900, height: 580)
}

#Preview("Main Window · Search Filtered") {
    let store = previewStore(mode: .dockOnly)
    store.searchQuery = "Kestrel"
    return WallboardView(
        store: store,
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {}
    )
    .frame(width: 900, height: 580)
}

#Preview("Popover · Active Builds") {
    MenuBarPopoverView(
        store: previewStore(mode: .dockAndMenuBar),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenMainWindow: {},
        onOpenSettings: {}
    )
}

#Preview("Popover · All Clear") {
    MenuBarPopoverView(
        store: previewStore(mode: .dockAndMenuBar, allClear: true),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenMainWindow: {},
        onOpenSettings: {}
    )
}

#Preview("Settings · General & Display Mode") {
    SettingsView(store: previewStore(mode: .dockOnly), initialTab: .general)
}

#Preview("Settings · App Store Connect") {
    SettingsView(store: previewStore(mode: .dockAndMenuBar), initialTab: .asc)
}

#Preview("Settings · Agent Hooks") {
    SettingsView(store: previewStore(mode: .dockAndMenuBar), initialTab: .agents)
}
