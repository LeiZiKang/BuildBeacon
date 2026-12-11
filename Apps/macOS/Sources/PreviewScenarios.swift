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
    store.projectHistories["proj-kestrel"] = SampleBuildFixtures.projectHistory(now: fixedPreviewNow)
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

#Preview("Menu Bar Icon · Traffic-Light States") {
    let states: [(String, MenuBarIconState)] = [
        ("Idle (Blue)", .idle),
        ("3 Running", .active(count: 3)),
        ("All Passed", .succeeded),
        ("2 Failed", .failed(count: 2)),
        ("Auth Stale", .stale)
    ]
    VStack(spacing: 18) {
        menuBarStripPreview(title: "Dark Menu Bar", background: Color(red: 0.13, green: 0.14, blue: 0.16), foreground: .white, states: states)
        menuBarStripPreview(title: "Light Menu Bar", background: Color(red: 0.90, green: 0.91, blue: 0.93), foreground: Color(red: 0.12, green: 0.13, blue: 0.16), states: states)
    }
    .padding(24)
    .background(Color(red: 0.08, green: 0.085, blue: 0.095))
}

private func menuBarStripPreview(
    title: String,
    background: Color,
    foreground: Color,
    states: [(String, MenuBarIconState)]
) -> some View {
    VStack(alignment: .leading, spacing: 8) {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
        HStack(spacing: 22) {
            ForEach(states, id: \.0) { label, state in
                VStack(spacing: 6) {
                    Image(nsImage: MenuBarIconRenderer.render(state: state))
                        .interpolation(.high)
                        .frame(width: 18, height: 18)
                    Text(label)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(foreground.opacity(0.82))
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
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
