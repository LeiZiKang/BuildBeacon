import BuildBeaconCore
import SwiftUI
import UniformTypeIdentifiers

/// App Store Connect API settings tab with privacy-safe connected key card and compute budget settings.
struct ASCSettingsTab: View {
    @Bindable var store: BuildMonitorStore

    @State private var issuerID = ""
    @State private var keyID = ""
    @State private var privateKeyPEM = ""
    @State private var importedFileName: String?
    @State private var isEditingCredentials = false
    @State private var showManualPEM = false
    @State private var showingKeyImporter = false
    @State private var connectionStatus: String?
    @State private var connectionIsError = false
    @State private var isTesting = false
    @State private var calibrationInput = ""
    @State private var calibrationStatus: String?

    private var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    var body: some View {
        Form {
            if store.hasASCCredentials && !isEditingCredentials {
                ascConnectedSection
            } else {
                ascEditorSection
            }

            computeBudgetSection

            ASCProjectsSection(store: store, draftCredentials: draftCredentials)
        }
        .formStyle(.grouped)
        .onAppear {
            if isPreview {
                keyID = "DEMOKEY123"
                issuerID = "11111111-2222-3333-4444-555555555555"
                return
            }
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
                    importedFileName = url.lastPathComponent
                    let filename = url.deletingPathExtension().lastPathComponent
                    if keyID.isEmpty, filename.hasPrefix("AuthKey_") {
                        keyID = String(filename.dropFirst("AuthKey_".count))
                    }
                }
            }
        }
    }

    private var ascConnectedSection: some View {
        Section {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(BuildState.succeeded.tint)

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 6) {
                        Text("Connected to App Store Connect")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Keychain")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    Text("Key ID: \(keyID.isEmpty ? "Saved" : keyID)  ·  Issuer: \(maskedIssuerID)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(.vertical, 2)

            HStack(spacing: 10) {
                Button("Test Connection") {
                    Task { await runConnectionTest() }
                }
                .disabled(isTesting || !draftCredentials.isComplete)

                Button("Replace Key…") {
                    importedFileName = nil
                    showManualPEM = false
                    privateKeyPEM = ""
                    isEditingCredentials = true
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Remove", role: .destructive) {
                    guard store.clearCredentials() else {
                        connectionStatus = "Could not remove credentials from Keychain."
                        connectionIsError = true
                        return
                    }
                    Task { await store.refresh() }
                    issuerID = ""
                    keyID = ""
                    privateKeyPEM = ""
                    importedFileName = nil
                    isEditingCredentials = false
                    connectionStatus = "Credentials removed from Keychain."
                    connectionIsError = false
                }
            }

            if let connectionStatus {
                Label(connectionStatus, systemImage: connectionIsError ? "xmark.octagon.fill" : "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(connectionIsError ? BuildState.failed.tint : BuildState.succeeded.tint)
            }
        } header: {
            Text("App Store Connect API Key")
        } footer: {
            Text("Your private .p8 key stays hidden inside macOS Keychain and is never displayed in plaintext or written to ~/.buildbeacon/.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var ascEditorSection: some View {
        Section {
            TextField("Issuer ID (UUID)", text: $issuerID)
                .textFieldStyle(.roundedBorder)
            TextField("Key ID (10 chars)", text: $keyID)
                .textFieldStyle(.roundedBorder)

            HStack {
                Text("Private Key (.p8)")
                    .font(.subheadline.weight(.medium))
                Spacer()
                if let importedFileName {
                    Label(importedFileName, systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(BuildState.succeeded.tint)
                }
                Button("Choose .p8 File…") {
                    showingKeyImporter = true
                }
                .controlSize(.small)
            }

            DisclosureGroup("Or paste .p8 PEM manually", isExpanded: $showManualPEM) {
                TextEditor(text: $privateKeyPEM)
                    .font(.system(size: 10.5, design: .monospaced))
                    .frame(height: 76)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                    )
            }
            .font(.caption)
            .foregroundStyle(.secondary)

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
                    Button("Cancel") {
                        loadExistingCredentials()
                        isEditingCredentials = false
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
    }

    private var computeBudgetSection: some View {
        Section {
            Toggle("Show monthly compute budget strip", isOn: showBudgetBinding)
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

                HStack(spacing: 8) {
                    TextField("Calibrate", text: $calibrationInput, prompt: Text("ASC Usage used (e.g. 5h 22m)"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))
                    Button("Calibrate") {
                        let err = store.calibrateComputeBudget(realUsedInput: calibrationInput)
                        calibrationStatus = err ?? "Calibrated (compute factor \(Int((store.preferences.computeRatio * 100).rounded()))%)."
                        if err == nil { calibrationInput = "" }
                    }
                    .controlSize(.small)
                    .disabled(calibrationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if let calibrationStatus {
                    Text(calibrationStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Xcode Cloud Monthly Budget (Estimated)")
        } footer: {
            Text("Apple's public ASC REST API exposes wall-clock action time rather than billed compute hours, so BuildBeacon applies a ~\(Int((store.preferences.computeRatio * 100).rounded()))% compute factor (calibratable anytime against ASC Usage).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var draftCredentials: ASCCredentials {
        ASCCredentials(issuerID: issuerID, keyID: keyID, privateKeyPEM: privateKeyPEM)
    }

    private var maskedIssuerID: String {
        guard issuerID.count >= 8 else { return issuerID.isEmpty ? "Saved" : issuerID }
        return "\(issuerID.prefix(4))…\(issuerID.suffix(4))"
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
            isEditingCredentials = false
            importedFileName = nil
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
            if error is CancellationError { return }
            connectionStatus = error.localizedDescription
            connectionIsError = true
        }
    }

    private var showBudgetBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.showComputeBudget },
            set: { newValue in
                var updated = store.preferences
                updated.showComputeBudget = newValue
                store.savePreferences(updated)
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
}
