import AppKit
import BuildBeaconCore
import SwiftUI

/// Settings tab for notifying coding agents when their Xcode Cloud build finishes.
struct AgentHooksSettingsTab: View {
    @Bindable var store: BuildMonitorStore
    @State private var testResult: String?
    @State private var isSendingTest = false

    var body: some View {
        Form {
            Section {
                Toggle("Enable Agent Completion Dispatch", isOn: hookBinding(\.enabled))

                TextField("Global Webhook URL (optional)", text: hookBinding(\.globalWebhookURL))
                    .textFieldStyle(.roundedBorder)

                Toggle("Allow local shell hooks (opt-in)", isOn: hookBinding(\.allowShellHooks))

                if store.preferences.agentHooks.allowShellHooks {
                    TextField("Global Shell Command (optional)", text: hookBinding(\.globalShellCommand))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11.5, design: .monospaced))
                }

                HStack(spacing: 10) {
                    Button("Send Test Event") {
                        Task { await triggerTestEvent() }
                    }
                    .disabled(isSendingTest)

                    Button("Copy `buildbeacon wait` Snippet") {
                        let snippet = "buildbeacon wait --project \"MyApp\" --commit \"$(git rev-parse --short HEAD)\" --agent \"Coding Agent\""
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(snippet, forType: .string)
                        testResult = "Copied CLI wait snippet to clipboard."
                    }
                    .buttonStyle(.bordered)
                }

                if let testResult {
                    Text(testResult)
                        .font(.caption)
                        .foregroundStyle(BuildState.succeeded.tint)
                }
            } header: {
                Text("Wake Up Coding Agents on Build Completion")
            } footer: {
                Text("BuildBeacon writes non-secret snapshots to ~/.buildbeacon/state.json, completion events to events.jsonl, and failure diagnostics to diagnostics/. Agents never access your App Store Connect .p8 key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Active Agent Watches (\(store.agentWatches.count))") {
                if store.agentWatches.isEmpty {
                    Text("No agents are currently watching a build. Run `buildbeacon wait` or `buildbeacon watch add` after pushing a commit.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.agentWatches) { watch in
                        HStack(spacing: 8) {
                            Image(systemName: "cpu")
                                .foregroundStyle(BuildState.running.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(watch.agentLabel)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(watchSummary(watch))
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                store.removeWatch(id: watch.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            store.reloadWatches()
        }
    }

    private func watchSummary(_ watch: AgentWatchRule) -> String {
        let parts = [watch.project, watch.branch, watch.commitPrefix].compactMap { $0 }
        let target = parts.isEmpty ? "any build" : parts.joined(separator: " · ")
        return "\(target) (\(watch.oneShot ? "one-shot" : "persistent"))"
    }

    private func triggerTestEvent() async {
        isSendingTest = true
        defer { isSendingTest = false }
        let summary = await store.sendTestAgentEvent()
        testResult = "Logged \(summary.eventsLogged) event · \(summary.webhooksSent) webhook(s) · \(summary.shellHooksRun) shell hook(s)."
    }

    private func hookBinding<Value>(_ keyPath: WritableKeyPath<AgentHooksConfig, Value>) -> Binding<Value> {
        Binding(
            get: { store.preferences.agentHooks[keyPath: keyPath] },
            set: { newValue in
                var updated = store.preferences
                updated.agentHooks[keyPath: keyPath] = newValue
                store.savePreferences(updated)
            }
        )
    }
}
