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
        self.notifications = notifier
    }

    private var menuBarInsertedBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.displayMode.showsMenuBarItem },
            set: { isInserted in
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
            .syncAppPresentation(store: store, delegate: appDelegate)
        }
        .defaultSize(width: 1020, height: 640)
        .defaultLaunchBehavior(store.preferences.displayMode.opensMainWindowOnLaunch ? .presented : .suppressed)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
            }

            CommandGroup(after: .windowList) {
                Button("Show Main Window") {
                    openMainWindow()
                }
                .keyboardShortcut("1", modifiers: .command)
            }

            CommandMenu("Builds") {
                Button("Refresh Now") {
                    Task { await store.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.isRefreshing)

                Divider()

                Picker("Display Mode", selection: displayModeBinding) {
                    ForEach(AppDisplayMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbolName).tag(mode)
                    }
                }

                Divider()

                Toggle("Launch at Login", isOn: launchAtLoginBinding)
            }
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
            .syncAppPresentation(store: store, delegate: appDelegate)
        } label: {
            MenuBarStatusLabel(summary: store.summary)
                .syncAppPresentation(store: store, delegate: appDelegate)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(store: store, updater: updater, launchAtLogin: launchAtLogin)
                .syncAppPresentation(store: store, delegate: appDelegate)
        }
    }

    private var displayModeBinding: Binding<AppDisplayMode> {
        Binding(
            get: { store.preferences.displayMode },
            set: { newMode in
                var updated = store.preferences
                updated.displayMode = newMode
                store.savePreferences(updated)
            }
        )
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { enabled in
                launchAtLogin.setEnabled(enabled)
            }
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

/// Glanceable macOS menu bar item showing active build count badge at all times.
private struct MenuBarStatusLabel: View {
    let summary: DashboardSummary

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: iconName)
                .symbolRenderingMode(.hierarchical)
            if let badge = summary.menuBarBadgeText {
                Text(badge)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
    }

    private var iconName: String {
        if summary.activeCount > 0 {
            return "dot.radiowaves.left.and.right"
        }
        if summary.failedLatestProjects > 0 {
            return "exclamationmark.icloud.fill"
        }
        return "cloud.fill"
    }
}
