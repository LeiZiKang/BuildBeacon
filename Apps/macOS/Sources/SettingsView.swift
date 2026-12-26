import BuildBeaconCore
import SwiftUI

/// Configuration window for App Store Connect API, GitHub Actions, Agent Hooks, Updates, and General preferences.
struct SettingsView: View {
    @Bindable var store: BuildMonitorStore
    @Bindable var updater: SparkleUpdater
    @Bindable var launchAtLogin: LaunchAtLoginController

    enum SettingsTab: String, CaseIterable, Identifiable {
        case asc
        case github
        case agents
        case updates
        case general

        var id: String { rawValue }
        var title: String {
            switch self {
            case .asc: return "ASC API"
            case .github: return "GitHub"
            case .agents: return "Agent Hooks"
            case .updates: return "Updates"
            case .general: return "General"
            }
        }
    }

    @State private var selectedTab: SettingsTab

    init(
        store: BuildMonitorStore,
        updater: SparkleUpdater,
        launchAtLogin: LaunchAtLoginController,
        initialTab: SettingsTab = .asc
    ) {
        self.store = store
        self.updater = updater
        self.launchAtLogin = launchAtLogin
        _selectedTab = State(initialValue: initialTab)
    }

    private var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $selectedTab) {
                ForEach(SettingsTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Divider().opacity(0.45)

            Group {
                switch selectedTab {
                case .asc: ASCSettingsTab(store: store)
                case .github: GitHubSettingsTab(store: store)
                case .agents: AgentHooksSettingsTab(store: store)
                case .updates: UpdatesSettingsTab(updater: updater)
                case .general: generalTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 580, height: 580)
        .pinnedWindowLevel(store.preferences.isWindowPinned)
        .onAppear {
            guard !isPreview else { return }
            launchAtLogin.refresh()
        }
    }

    private var generalTab: some View {
        Form {
            Section {
                Picker("Display Mode", selection: binding(\.displayMode)) {
                    ForEach(AppDisplayMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbolName).tag(mode)
                    }
                }
                .pickerStyle(.inline)
            } header: {
                Text("App Presentation")
            } footer: {
                Text(store.preferences.displayMode.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Polling Interval") {
                Stepper(
                    "While builds are active: every \(store.preferences.activePollSeconds)s",
                    value: binding(\.activePollSeconds),
                    in: 10...60,
                    step: 5
                )
                Stepper(
                    "When idle: every \(store.preferences.idlePollSeconds)s",
                    value: binding(\.idlePollSeconds),
                    in: 30...300,
                    step: 15
                )
            }

            Section {
                Toggle("Notify when a build succeeds or fails", isOn: binding(\.notifyOnCompletion))
                Toggle("Launch BuildBeacon at login", isOn: launchAtLoginBinding)

                if launchAtLogin.status == .requiresApproval {
                    HStack(alignment: .center, spacing: 10) {
                        Label(
                            "Approve BuildBeacon in System Settings › General › Login Items & Extensions.",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(BuildState.queued.tint)
                        Spacer(minLength: 8)
                        Button("Open Login Items…") {
                            launchAtLogin.openSystemSettings()
                        }
                        .controlSize(.small)
                    }
                } else if let error = launchAtLogin.errorMessage {
                    HStack(alignment: .center, spacing: 10) {
                        Label(error, systemImage: "xmark.octagon.fill")
                            .font(.caption)
                            .foregroundStyle(BuildState.failed.tint)
                        Spacer(minLength: 8)
                        Button("Open Login Items…") {
                            launchAtLogin.openSystemSettings()
                        }
                        .controlSize(.small)
                    }
                }
            } header: {
                Text("System")
            } footer: {
                Text("Uses macOS Login Items to start BuildBeacon automatically when you sign in, respecting your chosen Display Mode.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { enabled in
                launchAtLogin.setEnabled(enabled)
            }
        )
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<MonitorPreferences, Value>) -> Binding<Value> {
        Binding(
            get: { store.preferences[keyPath: keyPath] },
            set: { newValue in
                var updated = store.preferences
                updated[keyPath: keyPath] = newValue
                store.savePreferences(updated)
            }
        )
    }
}
