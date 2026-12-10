import AppKit
import BuildBeaconCore
import SwiftUI

@main
struct BuildBeaconApp: App {
    @State private var store: BuildMonitorStore
    private let notifications: NotificationManager

    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    init() {
        let isPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        let monitor = isPreview ? BuildMonitorStore.previewActive() : BuildMonitorStore()
        let notifier = NotificationManager()
        if !isPreview {
            notifier.configure()
            monitor.onCompletions = { events in
                notifier.post(events: events)
            }
            monitor.startPolling()
        }
        _store = State(initialValue: monitor)
        self.notifications = notifier
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(
                store: store,
                onOpenWallboard: {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "wallboard")
                },
                onOpenSettings: {
                    NSApp.activate(ignoringOtherApps: true)
                    openSettings()
                }
            )
        } label: {
            MenuBarStatusLabel(summary: store.summary)
        }
        .menuBarExtraStyle(.window)

        Window("BuildBeacon Wallboard", id: "wallboard") {
            WallboardView(
                store: store,
                onOpenSettings: {
                    NSApp.activate(ignoringOtherApps: true)
                    openSettings()
                }
            )
        }
        .defaultSize(width: 860, height: 560)

        Settings {
            SettingsView(store: store)
        }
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
