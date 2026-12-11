import BuildBeaconCore
import SwiftUI
import UniformTypeIdentifiers

/// Configuration window for App Store Connect read-only API key, GitHub CLI fallback, and polling preferences.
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
    @State private var issuerID = ""
    @State private var keyID = ""
    @State private var privateKeyPEM = ""
    @State private var showingKeyImporter = false
    @State private var connectionStatus: String?
    @State private var connectionIsError = false
    @State private var isTesting = false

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
                case .asc: ascTab
                case .github: GitHubSettingsTab(store: store)
                case .agents: AgentHooksSettingsTab(store: store)
                case .updates: UpdatesSettingsTab(updater: updater)
                case .general: generalTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 580, height: 580)
        .onAppear {
            guard !isPreview else { return }
            launchAtLogin.refresh()
            loadExistingCredentials()
            if store.hasASCCredentials {
                Task { await store.loadASCProducts() }
            }
        }
        .fileImporter(
            isPresented: $showingKeyImporter,
            allowedContentTypes: [UTType(filenameExtension: "p8") ?? .plainText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let content = try? String(contentsOf: url, encoding: .utf8) {
                    privateKeyPEM = content.trimmingCharacters(in: .whitespacesAndNewlines)
                    // Apple names keys AuthKey_<KEYID>.p8; prefill Key ID if empty.
                    let filename = url.deletingPathExtension().lastPathComponent
                    if keyID.isEmpty, filename.hasPrefix("AuthKey_") {
                        keyID = String(filename.dropFirst("AuthKey_".count))
                    }
                }
            }
        }
    }

    private var ascTab: some View {
        Form {
            Section {
                TextField("Issuer ID (UUID)", text: $issuerID)
                    .textFieldStyle(.roundedBorder)
                TextField("Key ID (10 chars)", text: $keyID)
                    .textFieldStyle(.roundedBorder)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Private Key (.p8)")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Button("Choose .p8 File…") {
                            showingKeyImporter = true
                        }
                        .controlSize(.small)
                    }
                    TextEditor(text: $privateKeyPEM)
                        .font(.system(size: 10.5, design: .monospaced))
                        .frame(height: 82)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                        )
                }

                HStack(spacing: 10) {
                    Button("Test Connection") {
                        Task { await runConnectionTest() }
                    }
                    .disabled(isTesting || !draftCredentials.isComplete)

                    Button("Save to Keychain") {
                        saveDraftCredentials()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!draftCredentials.isComplete)

                    if store.hasASCCredentials {
                        Spacer()
                        Button("Remove", role: .destructive) {
                            store.clearCredentials()
                            issuerID = ""
                            keyID = ""
                            privateKeyPEM = ""
                            connectionStatus = "Credentials removed from Keychain."
                            connectionIsError = false
                        }
                    }
                }

                if let connectionStatus {
                    Label(connectionStatus, systemImage: connectionIsError ? "xmark.octagon.fill" : "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(connectionIsError ? BuildState.failed.tint : BuildState.succeeded.tint)
                }
            } header: {
                Text("Single Read-Only Key Covers Every Project in Your Team")
            } footer: {
                Text("Generate a read-only Developer key in App Store Connect › Users and Access › Integrations. Stored locally in macOS Keychain; never sent anywhere except api.appstoreconnect.apple.com.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            computeBudgetSection

            ASCProjectsSection(store: store, draftCredentials: draftCredentials)
        }
        .formStyle(.grouped)
    }

    private var computeBudgetSection: some View {
        Section {
            Toggle("Show monthly compute budget strip", isOn: binding(\.showComputeBudget))
            if store.preferences.showComputeBudget {
                Picker("Monthly Plan", selection: budgetHoursBinding) {
                    ForEach(ComputeBudgetPlan.allCases) { plan in
                        Text(plan.title).tag(plan.rawValue)
                    }
                }
                Stepper(
                    "Monthly reset day: Day \(store.preferences.computeBudgetResetDay)",
                    value: resetDayBinding,
                    in: 1...31
                )
            }
        } header: {
            Text("Xcode Cloud Monthly Budget (Estimated)")
        } footer: {
            Text("Apple's public ASC REST API does not expose billing quotas directly, so BuildBeacon estimates usage from per-action compute durations since your reset day and caches completed runs locally.")
                .font(.caption)
                .foregroundStyle(.secondary)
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

    private var draftCredentials: ASCCredentials {
        ASCCredentials(issuerID: issuerID, keyID: keyID, privateKeyPEM: privateKeyPEM)
    }

    private func loadExistingCredentials() {
        if let creds = store.loadCredentials() {
            issuerID = creds.issuerID
            keyID = creds.keyID
            privateKeyPEM = creds.privateKeyPEM
        }
    }

    private func saveDraftCredentials() {
        if store.saveCredentials(draftCredentials) {
            var prefs = store.preferences
            prefs.useAppStoreConnect = true
            store.savePreferences(prefs)
            connectionStatus = "Saved securely to macOS Keychain."
            connectionIsError = false
            Task {
                await store.loadASCProducts(using: draftCredentials)
                await store.refresh()
            }
        } else {
            connectionStatus = "Could not save credentials to Keychain."
            connectionIsError = true
        }
    }

    private func runConnectionTest() async {
        isTesting = true
        defer { isTesting = false }
        do {
            let count = try await store.testASCConnection(draftCredentials)
            connectionStatus = "Connected — discovered \(count) Xcode Cloud product\(count == 1 ? "" : "s")."
            connectionIsError = false
        } catch {
            connectionStatus = error.localizedDescription
            connectionIsError = true
        }
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { enabled in
                launchAtLogin.setEnabled(enabled)
            }
        )
    }

    private var budgetHoursBinding: Binding<Int> {
        Binding(
            get: { store.preferences.computeBudgetHours },
            set: { newValue in
                var updated = store.preferences
                updated.computeBudgetHours = newValue
                store.savePreferences(updated)
                store.recalculateComputeBudgetFromCache()
            }
        )
    }

    private var resetDayBinding: Binding<Int> {
        Binding(
            get: { store.preferences.computeBudgetResetDay },
            set: { newValue in
                var updated = store.preferences
                updated.computeBudgetResetDay = newValue
                store.savePreferences(updated)
                store.recalculateComputeBudgetFromCache()
                Task { await store.refreshComputeBudget(force: true) }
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
