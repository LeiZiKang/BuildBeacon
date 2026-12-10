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
        self.initialOpensMainWindowOnLaunch = monitor.preferences.displayMode.opensMainWindowOnLaunch
        self.notifications = notifier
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
                popoverBuilder: makeMenuBarPopover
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

        Settings {
            SettingsView(store: store, updater: updater, launchAtLogin: launchAtLogin)
        }
    }

    private func makeMenuBarPopover() -> AnyView {
        AnyView(
            MenuBarPopoverView(
                store: store,
                onOpenMainWindow: {
                    StatusBarController.shared.closePopover()
                    openMainWindow()
                },
                onSelectProject: { projectID in
                    StatusBarController.shared.closePopover()
                    mainSelection = .project(projectID)
                    openMainWindow()
                },
                onOpenSettings: {
                    StatusBarController.shared.closePopover()
                    openSettingsWindow()
                },
                onCheckForUpdates: {
                    StatusBarController.shared.closePopover()
                    updater.checkForUpdates()
                }
            )
        )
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
