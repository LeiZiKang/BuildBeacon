import BuildBeaconCore
import SwiftUI

/// Settings tab for opt-in GitHub Actions repository monitoring and GitHub CLI fallback.
struct GitHubSettingsTab: View {
    @Bindable var store: BuildMonitorStore

    @State private var manualRepoInput = ""
    @State private var manualError: String?
    @State private var repoSearch = ""

    private var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private var filteredCandidates: [GitHubActionsRepoCandidate] {
        let query = repoSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return store.availableGitHubRepos }
        return store.availableGitHubRepos.filter {
            $0.nameWithOwner.lowercased().contains(query)
        }
    }

    var body: some View {
        Form {
            actionsSection
            discoveredReposSection
            fallbackSection
        }
        .formStyle(.grouped)
        .onAppear {
            guard !isPreview else { return }
            if store.availableGitHubRepos.isEmpty {
                Task { await store.loadAvailableGitHubRepos() }
            }
        }
    }

    private var actionsSection: some View {
        Section {
            Toggle("Monitor GitHub Actions Workflows", isOn: binding(\.useGitHubActions))

            HStack(spacing: 8) {
                TextField(
                    "Repository",
                    text: $manualRepoInput,
                    prompt: Text("owner/repo (e.g. octocat/portfolio)")
                )
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .onSubmit(addManualRepo)

                Button("Add", action: addManualRepo)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(manualRepoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let manualError {
                Text(manualError)
                    .font(.caption)
                    .foregroundStyle(BuildState.failed.tint)
            }

            if store.preferences.githubActionsRepos.isEmpty {
                Text("No GitHub Actions repositories selected yet. Add an owner/repo above or check repositories from your account below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.preferences.githubActionsRepos, id: \.self) { slug in
                    selectedRepoRow(slug)
                }
            }
        } header: {
            Text("GitHub Actions CI/CD (\(store.preferences.githubActionsRepos.count) Selected)")
        } footer: {
            Text("Polls only selected repositories via your local authenticated `gh` CLI (1 API call per repo per poll), keeping GitHub rate limits low and your wallboard focused. Failed jobs & logs also feed `buildbeacon errors` and `buildbeacon wait`.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var discoveredReposSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField(
                    "Filter",
                    text: $repoSearch,
                    prompt: Text("Filter your GitHub repositories…")
                )
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))

                Button {
                    Task { await store.loadAvailableGitHubRepos() }
                } label: {
                    if store.isLoadingGitHubRepos {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.7)
                            .frame(width: 14, height: 14)
                    } else {
                        Label("Scan Repos", systemImage: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                }
                .controlSize(.small)
                .disabled(store.isLoadingGitHubRepos)
            }

            if let error = store.githubReposError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(BuildState.queued.tint)
            } else if filteredCandidates.isEmpty {
                Text(store.availableGitHubRepos.isEmpty
                     ? "Click Scan Repos to list repositories from your local `gh` account."
                     : "No repositories match \"\(repoSearch)\".")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredCandidates) { repo in
                            repoCheckboxRow(repo)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: 165)
            }
        } header: {
            Text("Discover From Local `gh` Account")
        }
    }

    private func repoCheckboxRow(_ repo: GitHubActionsRepoCandidate) -> some View {
        let isSelected = store.isTrackingGitHubActionsRepo(repo.nameWithOwner)
        return Button {
            store.toggleGitHubActionsRepo(repo.nameWithOwner)
            triggerRefreshIfLive()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)

                Text(repo.nameWithOwner)
                    .font(.system(size: 11.5, weight: isSelected ? .medium : .regular, design: .monospaced))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if repo.isPrivate {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                if let branch = repo.defaultBranch {
                    Text(branch)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
    }

    private var fallbackSection: some View {
        Section {
            Toggle("Enable Zero-Config Xcode Cloud via `gh` Fallback", isOn: binding(\.useGitHubFallback))
            Stepper(
                "Scan up to \(store.preferences.githubRepoLimit) recent repositories",
                value: binding(\.githubRepoLimit),
                in: 5...40,
                step: 5
            )
        } header: {
            Text("Xcode Cloud Check Runs Fallback")
        } footer: {
            Text("Used only when App Store Connect API is not configured or returns no projects. Projects already tracked via ASC are automatically deduplicated.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private static let emojiPresets = ["🌐", "📝", "🚀", "⚡", "🛠️", "📦", "🎨", "📱"]

    private func selectedRepoRow(_ slug: String) -> some View {
        let projectID = GitHubActionsProvider.projectID(for: slug)
        let currentEmoji = store.preferences.customProjectIcons[projectID]
        return HStack(spacing: 8) {
            Menu {
                Button("Auto (Favicon / Monogram)") {
                    setCustomEmoji(nil, for: projectID)
                }
                Divider()
                ForEach(Self.emojiPresets, id: \.self) { emoji in
                    Button("\(emoji)  Use \(emoji)") {
                        setCustomEmoji(emoji, for: projectID)
                    }
                }
            } label: {
                if let currentEmoji, !currentEmoji.isEmpty {
                    Text(currentEmoji)
                        .font(.system(size: 13))
                        .frame(width: 22, height: 22)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                } else {
                    Image(systemName: BuildDataSource.githubActions.symbolName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Choose custom project icon (Auto uses repo favicon)")

            Text(slug)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .lineLimit(1)

            Spacer()

            Button(role: .destructive) {
                store.removeGitHubActionsRepo(slug)
                triggerRefreshIfLive()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.borderless)
            .help("Stop monitoring \(slug)")
        }
    }

    private func setCustomEmoji(_ emoji: String?, for projectID: String) {
        var updated = store.preferences
        if let emoji, !emoji.isEmpty {
            updated.customProjectIcons[projectID] = emoji
        } else {
            updated.customProjectIcons.removeValue(forKey: projectID)
        }
        store.savePreferences(updated)
        ProjectIconStore.shared.syncCustomEmojis(updated.customProjectIcons)
    }

    private func addManualRepo() {
        let err = store.addGitHubActionsRepo(manualRepoInput)
        manualError = err
        if err == nil {
            manualRepoInput = ""
            triggerRefreshIfLive()
        }
    }

    private func triggerRefreshIfLive() {
        guard !isPreview else { return }
        Task { await store.refresh() }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<MonitorPreferences, Value>) -> Binding<Value> {
        Binding(
            get: { store.preferences[keyPath: keyPath] },
            set: { newValue in
                var updated = store.preferences
                updated[keyPath: keyPath] = newValue
                store.savePreferences(updated)
                triggerRefreshIfLive()
            }
        )
    }
}
