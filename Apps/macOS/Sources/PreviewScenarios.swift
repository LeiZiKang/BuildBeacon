import BuildBeaconCore
import SwiftUI

private let fixedPreviewNow = Date(timeIntervalSince1970: 1_765_000_000)

#Preview("Popover · Active Builds") {
    MenuBarPopoverView(
        store: BuildMonitorStore.previewActive(now: fixedPreviewNow),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenWallboard: {},
        onOpenSettings: {}
    )
}

#Preview("Popover · All Clear") {
    MenuBarPopoverView(
        store: BuildMonitorStore.previewAllClear(now: fixedPreviewNow),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenWallboard: {},
        onOpenSettings: {}
    )
}

#Preview("Wallboard · Multi-Project") {
    WallboardView(
        store: BuildMonitorStore.previewActive(now: fixedPreviewNow),
        liveTick: false,
        fixedNow: fixedPreviewNow,
        onOpenSettings: {}
    )
    .frame(width: 860, height: 560)
}

#Preview("Settings · Configuration") {
    SettingsView(store: BuildMonitorStore.previewActive(now: fixedPreviewNow))
}

#Preview("Settings · Agent Hooks") {
    SettingsView(store: BuildMonitorStore.previewActive(now: fixedPreviewNow), initialTab: .agents)
}
