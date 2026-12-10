import BuildBeaconCore
import SwiftUI

/// Menu bar commands isolated from `BuildBeaconApp.body` so observing `@Observable`
/// state (`store.isRefreshing`, `isWindowPinned`, `updater.canCheckForUpdates`) never
/// invalidates the root `AppGraph` scene hierarchy.
struct BuildBeaconCommands: Commands {
    let store: BuildMonitorStore
    let updater: SparkleUpdater
    let launchAtLogin: LaunchAtLoginController
    let onOpenMainWindow: () -> Void

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") {
                if updater.canCheckForUpdates {
                    updater.checkForUpdates()
                }
            }
        }

        CommandGroup(after: .windowList) {
            Button("Show Main Window") {
                onOpenMainWindow()
            }
            .keyboardShortcut("1", modifiers: .command)

            Toggle("Pin Window on Top", isOn: pinWindowBinding)
                .keyboardShortcut("p", modifiers: [.command, .shift])
        }

        CommandMenu("Builds") {
            Button("Refresh Now") {
                guard !store.isRefreshing else { return }
                Task { await store.refresh() }
            }
            .keyboardShortcut("r", modifiers: .command)

            Divider()

            Toggle("Launch at Login", isOn: launchAtLoginBinding)
        }
    }

    private var pinWindowBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.isWindowPinned },
            set: { isPinned in
                var updated = store.preferences
                updated.isWindowPinned = isPinned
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
}
