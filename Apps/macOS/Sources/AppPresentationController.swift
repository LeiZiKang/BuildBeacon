import AppKit
import BuildBeaconCore
import MacPresentationKit
import SwiftUI

extension AppDisplayMode {
    var kitMode: PresentationDisplayMode {
        switch self {
        case .dockOnly: return .dockOnly
        case .dockAndMenuBar: return .dockAndMenuBar
        case .menuBarOnly: return .menuBarOnly
        }
    }

    init(kitMode: PresentationDisplayMode) {
        switch kitMode {
        case .dockOnly: self = .dockOnly
        case .dockAndMenuBar: self = .dockAndMenuBar
        case .menuBarOnly: self = .menuBarOnly
        }
    }
}

/// Thin BuildBeacon adapter over `MacPresentationKit.MacPresentationEngine`.
/// Loads per-app defaults from bundled `presentation-defaults.json`, syncs traffic-light
/// Menu Bar icons + live Dock icons, and keeps app-level presentation decoupled from Main Window.
@MainActor
final class AppPresentationDelegate: NSObject, NSApplicationDelegate {
    let engine: MacPresentationEngine

    private let menuBarAnimator = MenuBarIconAnimator()
    private weak var store: BuildMonitorStore?
    private var didFinishLaunching = false

    override init() {
        let config = PresentationConfigLoader.load(
            from: .main,
            fallback: PresentationDefaultConfig(
                defaultDisplayMode: .dockOnly,
                allowedModes: PresentationDisplayMode.allCases,
                statusItemAutosaveName: "io.github.leizikang.buildbeacon.statusitem",
                opensMainWindowOnLaunchWhenDockVisible: true,
                terminateAfterLastWindowClosed: false,
                userDefaultsKey: "buildbeacon.presentation.displayMode.v1"
            )
        )
        let legacyMode = BuildMonitorStore.savedDisplayMode().kitMode
        self.engine = MacPresentationEngine(config: config, legacyMode: legacyMode)
        super.init()
    }

    func bind(
        store: BuildMonitorStore,
        popoverBuilder: @escaping () -> AnyView,
        fallbackMainContentBuilder: @escaping () -> AnyView,
        fallbackSettingsContentBuilder: @escaping () -> AnyView
    ) {
        self.store = store
        ProjectIconStore.shared.syncCustomEmojis(store.preferences.customProjectIcons)
        // Keep BuildBeaconCore's preferences aligned with the resolved kit mode on first launch.
        let resolvedAppMode = AppDisplayMode(kitMode: engine.displayMode)
        if store.preferences.displayMode != resolvedAppMode {
            var synced = store.preferences
            synced.displayMode = resolvedAppMode
            store.savePreferences(synced)
        }

        engine.configureWindows(
            popoverBuilder: popoverBuilder,
            mainWindow: MacPresentationEngine.FallbackWindowSpec(
                title: "BuildBeacon",
                identifier: BuildBeaconWindowID.main,
                size: NSSize(width: 660, height: 600),
                resizable: true,
                contentBuilder: fallbackMainContentBuilder
            ),
            settingsWindow: MacPresentationEngine.FallbackWindowSpec(
                title: "BuildBeacon Settings",
                identifier: "buildbeacon.settings.fallback",
                size: NSSize(width: 580, height: 580),
                resizable: false,
                contentBuilder: fallbackSettingsContentBuilder
            )
        )

        store.onPresentationInvalidated = { [weak self] in
            self?.schedulePresentationSync()
        }

        if didFinishLaunching {
            schedulePresentationSync()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        didFinishLaunching = true
        guard !AppPresentationCoordinator.isRunningInPreview else { return }
        if AppPresentationCoordinator.terminateIfDuplicateInstance() {
            return
        }
        let summary = store?.summary ?? DashboardSummary.from(runs: [])
        let state = MenuBarIconState.from(summary: summary)
        let appearance = MenuBarIconRenderer.appearance(
            state: state,
            glyph: MenuBarSourceGlyph.from(summary: summary),
            displayCount: max(1, state.activeCount),
            budProgress: state.hasRunningTasks ? 1.0 : 0.0,
            ringPhase: 0,
            tooltip: "BuildBeacon · \(summary.headline)"
        )
        engine.applyNow(
            statusAppearance: appearance,
            onDockUpdate: { showsDock in
                DockIconController.shared.update(
                    state: DockIconState.from(summary: summary),
                    showsDockIcon: showsDock
                )
            }
        )
        menuBarAnimator.sync(
            visible: engine.displayMode.showsMenuBarItem,
            summary: summary,
            host: engine.statusBarHost
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            engine.presentMainWindow()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        engine.config.terminateAfterLastWindowClosed
    }

    func presentMainWindow() {
        engine.presentMainWindow()
    }

    func presentSettingsWindow() {
        engine.presentSettingsWindow()
    }

    func closeMenuBarPopover() {
        engine.statusBarHost.closePopover()
    }

    func schedulePresentationSync() {
        guard !AppPresentationCoordinator.isRunningInPreview, let store else { return }
        ProjectIconStore.shared.syncCustomEmojis(store.preferences.customProjectIcons)
        let targetMode = store.preferences.displayMode.kitMode
        let summary = store.summary
        let state = MenuBarIconState.from(summary: summary)
        let appearance = MenuBarIconRenderer.appearance(
            state: state,
            glyph: MenuBarSourceGlyph.from(summary: summary),
            displayCount: max(1, state.activeCount),
            budProgress: state.hasRunningTasks ? 1.0 : 0.0,
            ringPhase: 0,
            tooltip: "BuildBeacon · \(summary.headline)"
        )
        let dockUpdate: (Bool) -> Void = { showsDock in
            DockIconController.shared.update(
                state: DockIconState.from(summary: summary),
                showsDockIcon: showsDock
            )
        }

        if engine.displayMode != targetMode {
            engine.setDisplayMode(targetMode, statusAppearance: appearance, onDockUpdate: dockUpdate)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.menuBarAnimator.sync(
                    visible: self.engine.displayMode.showsMenuBarItem,
                    summary: summary,
                    host: self.engine.statusBarHost
                )
            }
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.engine.applyActivationPolicy()
                dockUpdate(self.engine.displayMode.showsDockIcon)
                self.menuBarAnimator.sync(
                    visible: self.engine.displayMode.showsMenuBarItem,
                    summary: summary,
                    host: self.engine.statusBarHost
                )
            }
        }
    }
}

/// Process-level guards shared across BuildBeacon startup and previews.
@MainActor
enum AppPresentationCoordinator {
    static var isRunningInPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private static let knownBundleIDs = [
        "io.github.leizikang.buildbeacon",
        "io.github.leizikang.buildbeacon.debug"
    ]

    static func existingOtherInstance() -> NSRunningApplication? {
        guard !isRunningInPreview else { return nil }
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let candidateIDs = Set(knownBundleIDs + [Bundle.main.bundleIdentifier].compactMap { $0 })
        for bundleID in candidateIDs {
            let matches = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            if let other = matches.first(where: { $0.processIdentifier != selfPID && !$0.isTerminated }) {
                return other
            }
        }
        return nil
    }

    @discardableResult
    static func terminateIfDuplicateInstance() -> Bool {
        guard let existing = existingOtherInstance() else { return false }
        existing.activate()
        NSApp?.terminate(nil)
        return true
    }
}

/// Registers SwiftUI scene window openers with `MacPresentationEngine` once a SwiftUI scene mounts.
private struct SceneOpenersRegistrationModifier: ViewModifier {
    let delegate: AppPresentationDelegate

    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !AppPresentationCoordinator.isRunningInPreview else { return }
                delegate.engine.swiftUIOpenMainWindow = {
                    openWindow(id: BuildBeaconWindowID.main)
                    NSApp?.activate(ignoringOtherApps: true)
                }
                delegate.engine.swiftUIOpenSettingsWindow = {
                    NSApp?.activate(ignoringOtherApps: true)
                    openSettings()
                }
            }
    }
}

enum BuildBeaconWindowID {
    static let main = "main"
}

extension View {
    func registerSceneOpeners(with delegate: AppPresentationDelegate) -> some View {
        modifier(SceneOpenersRegistrationModifier(delegate: delegate))
    }
}
