import AppKit
import BuildBeaconCore
import SwiftUI

/// Handles AppKit presentation lifecycle independently of whether the Main Window is open.
/// Ensures `Menu Bar Only` creates its `NSStatusItem` on cold launch (when the Main Window
/// is suppressed) and responds immediately when Display Mode changes in Settings.
@MainActor
final class AppPresentationDelegate: NSObject, NSApplicationDelegate {
    var onReopenMainWindow: (() -> Void)?
    var onOpenSettingsWindow: (() -> Void)?

    private weak var store: BuildMonitorStore?
    private var popoverBuilder: (() -> AnyView)?
    private var fallbackMainContentBuilder: (() -> AnyView)?
    private var fallbackSettingsContentBuilder: (() -> AnyView)?
    private var fallbackMainWindow: NSWindow?
    private var fallbackSettingsWindow: NSWindow?
    private var lastAppliedMode: AppDisplayMode?
    private var didFinishLaunching = false

    func bind(
        store: BuildMonitorStore,
        popoverBuilder: @escaping () -> AnyView,
        fallbackMainContentBuilder: @escaping () -> AnyView,
        fallbackSettingsContentBuilder: @escaping () -> AnyView
    ) {
        self.store = store
        self.popoverBuilder = popoverBuilder
        self.fallbackMainContentBuilder = fallbackMainContentBuilder
        self.fallbackSettingsContentBuilder = fallbackSettingsContentBuilder

        StatusBarController.shared.configure(popoverContentBuilder: popoverBuilder)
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
        if let popoverBuilder {
            StatusBarController.shared.configure(popoverContentBuilder: popoverBuilder)
        }
        let initialMode = store?.preferences.displayMode ?? BuildMonitorStore.savedDisplayMode()
        let initialSummary = store?.summary ?? DashboardSummary.from(runs: [])
        lastAppliedMode = initialMode
        AppPresentationCoordinator.apply(mode: initialMode, summary: initialSummary)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            presentMainWindow()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep polling and agent wakeup active in the background until the user explicitly quits.
        false
    }

    func presentMainWindow() {
        NSApp?.activate(ignoringOtherApps: true)
        if let onReopenMainWindow {
            onReopenMainWindow()
            return
        }
        if let existing = existingWindow(matchingIdentifier: BuildBeaconWindowID.main, title: "BuildBeacon") {
            existing.deminiaturize(nil)
            existing.makeKeyAndOrderFront(nil)
            return
        }
        guard let builder = fallbackMainContentBuilder else { return }
        let window = fallbackMainWindow ?? makeWindow(
            title: "BuildBeacon",
            identifier: BuildBeaconWindowID.main,
            size: NSSize(width: 660, height: 600),
            resizable: true,
            content: builder()
        )
        fallbackMainWindow = window
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }

    func presentSettingsWindow() {
        NSApp?.activate(ignoringOtherApps: true)
        if let onOpenSettingsWindow {
            onOpenSettingsWindow()
            return
        }
        if let existing = existingWindow(matchingIdentifier: "com_apple_SwiftUI_Settings_window", title: "BuildBeacon Settings") {
            existing.deminiaturize(nil)
            existing.makeKeyAndOrderFront(nil)
            return
        }
        guard let builder = fallbackSettingsContentBuilder else { return }
        let window = fallbackSettingsWindow ?? makeWindow(
            title: "BuildBeacon Settings",
            identifier: "buildbeacon.settings.fallback",
            size: NSSize(width: 580, height: 580),
            resizable: false,
            content: builder()
        )
        fallbackSettingsWindow = window
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }

    func schedulePresentationSync() {
        guard !AppPresentationCoordinator.isRunningInPreview, let store else { return }
        let mode = store.preferences.displayMode
        let summary = store.summary
        let transitionedToDockOnly = (lastAppliedMode != nil && lastAppliedMode != mode && mode == .dockOnly)
        lastAppliedMode = mode

        // Dispatch AppKit presentation updates off any active SwiftUI view-update transaction
        // to avoid recursive AppGraph/AppKitWindowController updates on macOS 27.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            AppPresentationCoordinator.apply(
                mode: mode,
                summary: summary,
                ensureMainWindowVisible: transitionedToDockOnly,
                openMainWindow: { [weak self] in self?.presentMainWindow() }
            )
        }
    }

    private func existingWindow(matchingIdentifier id: String, title: String) -> NSWindow? {
        NSApp?.windows.first { window in
            window.identifier?.rawValue == id || window.title == title
        }
    }

    private func makeWindow(
        title: String,
        identifier: String,
        size: NSSize,
        resizable: Bool,
        content: AnyView
    ) -> NSWindow {
        var mask: NSWindow.StyleMask = [.titled, .closable, .miniaturizable]
        if resizable {
            mask.insert(.resizable)
        }
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: mask,
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.identifier = NSUserInterfaceItemIdentifier(identifier)
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: content)
        window.center()
        return window
    }
}

/// Applies macOS activation policy (Dock visibility), native status item, and live Dock icon at runtime.
@MainActor
enum AppPresentationCoordinator {
    static var isRunningInPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private static let knownBundleIDs = [
        "io.github.leizikang.buildbeacon",
        "io.github.leizikang.buildbeacon.debug"
    ]

    /// Returns any already-running BuildBeacon process (across Debug & Release bundle IDs)
    /// so multiple instances never race to overwrite ~/.buildbeacon/state.json.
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

    static func applyActivationPolicy(for mode: AppDisplayMode) {
        guard !isRunningInPreview, let app = NSApp else { return }
        let target: NSApplication.ActivationPolicy = mode.showsDockIcon ? .regular : .accessory
        if app.activationPolicy() != target {
            app.setActivationPolicy(target)
        }
    }

    static func apply(
        mode: AppDisplayMode,
        summary: DashboardSummary,
        ensureMainWindowVisible: Bool = false,
        openMainWindow: (() -> Void)? = nil
    ) {
        guard !isRunningInPreview, let app = NSApp else { return }
        StatusBarController.shared.sync(mode: mode, summary: summary)
        applyActivationPolicy(for: mode)
        DockIconController.shared.update(
            state: DockIconState.from(summary: summary),
            showsDockIcon: mode.showsDockIcon
        )

        if ensureMainWindowVisible {
            openMainWindow?()
            app.activate(ignoringOtherApps: true)
        }
    }
}

/// Registers SwiftUI scene window openers with `AppPresentationDelegate` when a SwiftUI window appears.
private struct SceneOpenersRegistrationModifier: ViewModifier {
    let delegate: AppPresentationDelegate

    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !AppPresentationCoordinator.isRunningInPreview else { return }
                delegate.onReopenMainWindow = {
                    openWindow(id: BuildBeaconWindowID.main)
                    NSApp?.activate(ignoringOtherApps: true)
                }
                delegate.onOpenSettingsWindow = {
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
