import AppKit
import BuildBeaconCore
import SwiftUI

@main
struct BuildBeaconApp: App {
    @NSApplicationDelegateAdaptor(AppPresentationDelegate.self) private var appDelegate
    @State private var store: BuildMonitorStore
    @State private var updater: SparkleUpdater
    @State private var launchAtLogin: LaunchAtLoginController
    @State private var mainSelection: MainWindowSelection = .overview
    @State private var showsMenuBarItem: Bool
    private let initialOpensMainWindowOnLaunch: Bool
    private let notifications: NotificationManager

    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    init() {
        let isPreview = AppPresentationCoordinator.isRunningInPreview
        let monitor = isPreview ? BuildMonitorStore.previewActive() : BuildMonitorStore()
        let sparkle = SparkleUpdater(isPreview: isPreview)
        let loginController = isPreview
            ? LaunchAtLoginController.preview(status: .enabled)
            : LaunchAtLoginController()
        let notifier = NotificationManager()
        if !isPreview && AppPresentationCoordinator.existingOtherInstance() == nil {
            notifier.configure()
            monitor.onCompletions = { events in
                notifier.post(events: events)
            }
            monitor.startPolling()
        }
        _store = State(initialValue: monitor)
        _updater = State(initialValue: sparkle)
        _launchAtLogin = State(initialValue: loginController)
        _showsMenuBarItem = State(initialValue: monitor.preferences.displayMode.showsMenuBarItem)
        self.initialOpensMainWindowOnLaunch = monitor.preferences.displayMode.opensMainWindowOnLaunch
        self.notifications = notifier
    }

    private var menuBarInsertedBinding: Binding<Bool> {
        Binding(
            get: { showsMenuBarItem },
            set: { isInserted in
                showsMenuBarItem = isInserted
                var updated = store.preferences
                if !isInserted {
                    updated.displayMode = .dockOnly
                } else if updated.displayMode == .dockOnly {
                    updated.displayMode = .dockAndMenuBar
                }
                store.savePreferences(updated)
            }
        )
    }

    var body: some Scene {
        Window("BuildBeacon", id: BuildBeaconWindowID.main) {
            WallboardView(
                store: store,
                selection: $mainSelection,
                onOpenSettings: openSettingsWindow,
                onCheckForUpdates: { updater.checkForUpdates() }
            )
            .syncAppPresentation(
                store: store,
                delegate: appDelegate,
                showsMenuBarItem: $showsMenuBarItem
            )
        }
        .defaultSize(width: 660, height: 600)
        .defaultLaunchBehavior(initialOpensMainWindowOnLaunch ? .presented : .suppressed)
        .commands {
            BuildBeaconCommands(
                store: store,
                updater: updater,
                launchAtLogin: launchAtLogin,
                onOpenMainWindow: openMainWindow
            )
        }

        MenuBarExtra(isInserted: menuBarInsertedBinding) {
            MenuBarPopoverView(
                store: store,
                onOpenMainWindow: openMainWindow,
                onSelectProject: { projectID in
                    mainSelection = .project(projectID)
                    openMainWindow()
                },
                onOpenSettings: openSettingsWindow,
                onCheckForUpdates: { updater.checkForUpdates() }
            )
        } label: {
            MenuBarStatusLabel(store: store)
                .syncAppPresentation(
                    store: store,
                    delegate: appDelegate,
                    showsMenuBarItem: $showsMenuBarItem
                )
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(store: store, updater: updater, launchAtLogin: launchAtLogin)
        }
    }

    private func openMainWindow() {
        NSApp?.activate(ignoringOtherApps: true)
        openWindow(id: BuildBeaconWindowID.main)
    }

    private func openSettingsWindow() {
        NSApp?.activate(ignoringOtherApps: true)
        openSettings()
    }
}

/// Glanceable macOS menu bar item showing active build count badge at all times.
/// Reads `store.summary` inside its own `View.body` so `BuildBeaconApp.body` stays static.
private struct MenuBarStatusLabel: View {
    let store: BuildMonitorStore

    var body: some View {
        let summary = store.summary
        HStack(spacing: 4) {
            Image(systemName: iconName(for: summary))
                .symbolRenderingMode(.hierarchical)
            if let badge = summary.menuBarBadgeText {
                Text(badge)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
    }

    private func iconName(for summary: DashboardSummary) -> String {
        if summary.activeCount > 0 {
            return "dot.radiowaves.left.and.right"
        }
        if summary.failedLatestProjects > 0 {
            return "exclamationmark.icloud.fill"
        }
        return "cloud.fill"
    }
}
