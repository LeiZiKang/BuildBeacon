import AppKit
import BuildBeaconCore
import SwiftUI

/// Handles Dock icon clicks and keeps background build monitoring alive after the Main Window is closed.
@MainActor
final class AppPresentationDelegate: NSObject, NSApplicationDelegate {
    var onReopenMainWindow: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !AppPresentationCoordinator.isRunningInPreview else { return }
        if AppPresentationCoordinator.terminateIfDuplicateInstance() {
            return
        }
        AppPresentationCoordinator.applyActivationPolicy(for: BuildMonitorStore.savedDisplayMode())
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            onReopenMainWindow?()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep polling and agent wakeup active in the background until the user explicitly quits.
        false
    }
}

/// Applies macOS activation policy (Dock visibility) and live dynamic Dock icon state at runtime.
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

    static func updateDockIcon(mode: AppDisplayMode, summary: DashboardSummary) {
        guard !isRunningInPreview else { return }
        DockIconController.shared.update(
            state: DockIconState.from(summary: summary),
            showsDockIcon: mode.showsDockIcon
        )
    }
}

/// Keeps Dock visibility, Dock reopen behavior, and live animated Dock icon in sync with store state.
private struct AppPresentationSyncModifier: ViewModifier {
    let store: BuildMonitorStore
    let delegate: AppPresentationDelegate
    @Binding var showsMenuBarItem: Bool

    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !AppPresentationCoordinator.isRunningInPreview else { return }
                delegate.onReopenMainWindow = {
                    openWindow(id: BuildBeaconWindowID.main)
                    NSApp?.activate(ignoringOtherApps: true)
                }
                if showsMenuBarItem != store.preferences.displayMode.showsMenuBarItem {
                    showsMenuBarItem = store.preferences.displayMode.showsMenuBarItem
                }
                AppPresentationCoordinator.apply(
                    mode: store.preferences.displayMode,
                    summary: store.summary
                )
            }
            .onChange(of: store.preferences.displayMode) { _, newMode in
                if showsMenuBarItem != newMode.showsMenuBarItem {
                    showsMenuBarItem = newMode.showsMenuBarItem
                }
                AppPresentationCoordinator.apply(
                    mode: newMode,
                    summary: store.summary,
                    ensureMainWindowVisible: newMode == .dockOnly,
                    openMainWindow: { openWindow(id: BuildBeaconWindowID.main) }
                )
            }
            .onChange(of: store.summary) { _, newSummary in
                AppPresentationCoordinator.updateDockIcon(
                    mode: store.preferences.displayMode,
                    summary: newSummary
                )
            }
    }
}

enum BuildBeaconWindowID {
    static let main = "main"
}

extension View {
    func syncAppPresentation(
        store: BuildMonitorStore,
        delegate: AppPresentationDelegate,
        showsMenuBarItem: Binding<Bool>
    ) -> some View {
        modifier(
            AppPresentationSyncModifier(
                store: store,
                delegate: delegate,
                showsMenuBarItem: showsMenuBarItem
            )
        )
    }
}
