import AppKit
import BuildBeaconCore
import SwiftUI

/// Bridges the selected project between `WallboardView` and `MenuBarPopoverView`
/// even when the Main Window is created lazily from an AppKit fallback window.
@MainActor
@Observable
final class MainWindowNavigationState {
    var selection: MainWindowSelection = .overview
}

@main
struct BuildBeaconApp: App {
    @NSApplicationDelegateAdaptor(AppPresentationDelegate.self) private var appDelegate
    @State private var store: BuildMonitorStore
    @State private var updater: SparkleUpdater
    @State private var launchAtLogin: LaunchAtLoginController
    @State private var navigation: MainWindowNavigationState
    private let initialOpensMainWindowOnLaunch: Bool
    private let notifications: NotificationManager

    init() {
        let isPreview = AppPresentationCoordinator.isRunningInPreview
        let monitor = isPreview ? BuildMonitorStore.previewActive() : BuildMonitorStore()
        let sparkle = SparkleUpdater(isPreview: isPreview)
        let loginController = isPreview
            ? LaunchAtLoginController.preview(status: .enabled)
            : LaunchAtLoginController()
        let nav = MainWindowNavigationState()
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
        _navigation = State(initialValue: nav)
        self.initialOpensMainWindowOnLaunch = _appDelegate.wrappedValue.engine.shouldOpenMainWindowOnLaunch
        self.notifications = notifier

        if !isPreview {
            let delegate = appDelegate
            delegate.bind(
                store: monitor,
                popoverBuilder: {
                    Self.makeMenuBarPopover(
                        store: monitor,
                        updater: sparkle,
                        navigation: nav,
                        delegate: delegate
                    )
                },
                fallbackMainContentBuilder: {
                    Self.makeMainWindowContent(
                        store: monitor,
                        updater: sparkle,
                        navigation: nav,
                        delegate: delegate
                    )
                },
                fallbackSettingsContentBuilder: {
                    AnyView(
                        SettingsView(
                            store: monitor,
                            updater: sparkle,
                            launchAtLogin: loginController
                        )
                        .registerSceneOpeners(with: delegate)
                    )
                }
            )
        }
    }

    var body: some Scene {
        Window("BuildBeacon", id: BuildBeaconWindowID.main) {
            Self.makeMainWindowContent(
                store: store,
                updater: updater,
                navigation: navigation,
                delegate: appDelegate
            )
        }
        .defaultSize(width: 660, height: 600)
        .defaultLaunchBehavior(initialOpensMainWindowOnLaunch ? .presented : .suppressed)
        .commands {
            BuildBeaconCommands(
                store: store,
                updater: updater,
                launchAtLogin: launchAtLogin,
                onOpenMainWindow: { appDelegate.presentMainWindow() }
            )
        }

        Settings {
            SettingsView(store: store, updater: updater, launchAtLogin: launchAtLogin)
                .registerSceneOpeners(with: appDelegate)
        }
    }

    private static func makeMainWindowContent(
        store: BuildMonitorStore,
        updater: SparkleUpdater,
        navigation: MainWindowNavigationState,
        delegate: AppPresentationDelegate
    ) -> AnyView {
        AnyView(
            WallboardSceneHost(
                store: store,
                navigation: navigation,
                onOpenSettings: { delegate.presentSettingsWindow() },
                onCheckForUpdates: { updater.checkForUpdates() }
            )
            .registerSceneOpeners(with: delegate)
        )
    }

    private static func makeMenuBarPopover(
        store: BuildMonitorStore,
        updater: SparkleUpdater,
        navigation: MainWindowNavigationState,
        delegate: AppPresentationDelegate
    ) -> AnyView {
        AnyView(
            MenuBarPopoverView(
                store: store,
                onOpenMainWindow: {
                    delegate.closeMenuBarPopover()
                    delegate.presentMainWindow()
                },
                onSelectProject: { projectID in
                    delegate.closeMenuBarPopover()
                    navigation.selection = .project(projectID)
                    delegate.presentMainWindow()
                },
                onOpenSettings: {
                    delegate.closeMenuBarPopover()
                    delegate.presentSettingsWindow()
                },
                onCheckForUpdates: {
                    delegate.closeMenuBarPopover()
                    updater.checkForUpdates()
                }
            )
        )
    }
}

private struct WallboardSceneHost: View {
    let store: BuildMonitorStore
    @Bindable var navigation: MainWindowNavigationState
    let onOpenSettings: () -> Void
    let onCheckForUpdates: () -> Void

    var body: some View {
        WallboardView(
            store: store,
            selection: $navigation.selection,
            onOpenSettings: onOpenSettings,
            onCheckForUpdates: onCheckForUpdates
        )
    }
}
