import Foundation
import Observation

/// Detects builds that transitioned from an active state to a terminal state between polls.
public enum BuildTransitionDetector {
    public static func detectCompletions(
        previous: [CloudBuildRun],
        current: [CloudBuildRun]
    ) -> [BuildCompletionEvent] {
        let prevByID = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0.state) })
        return current.compactMap { run in
            guard let oldState = prevByID[run.id],
                  oldState.isActive,
                  !run.state.isActive else {
                return nil
            }
            return BuildCompletionEvent(build: run, previousState: oldState)
        }
    }
}

/// Main `@Observable` state store for BuildBeacon's menu bar popover and Wallboard window.
@MainActor
@Observable
public final class BuildMonitorStore {
    public var builds: [CloudBuildRun]
    public var filter: BuildFilter
    public var searchQuery: String
    public var preferences: MonitorPreferences
    public var isRefreshing: Bool
    public var lastUpdated: Date?
    public var lastError: String?
    public var hasASCCredentials: Bool
    public var ascProducts: [ASCProduct]
    public var isLoadingASCProducts: Bool
    public var ascProductsError: String?
    public var agentWatches: [AgentWatchRule]
    public var projectHistories: [String: [CloudBuildRun]]
    public var loadingHistoryProjectIDs: Set<String>
    public var historyErrors: [String: String]
    public var projectFreshness: [String: ProjectFreshness]
    public var diagnosticsByRunID: [String: BuildFailureDiagnostics]
    public var loadingDiagnosticRunIDs: Set<String>
    public var buildDetailsByRunID: [String: BuildRunDetail]
    public var loadingDetailRunIDs: Set<String>
    public var detailErrors: [String: String]
    public var computeBudget: ComputeBudgetSnapshot?
    public var isRefreshingBudget: Bool
    public var availableGitHubRepos: [GitHubActionsRepoCandidate]
    public var isLoadingGitHubRepos: Bool
    public var githubReposError: String?

    @ObservationIgnored let keychain: any ASCCredentialStoring
    @ObservationIgnored let ascClient: ASCClient
    @ObservationIgnored let githubProvider: GitHubChecksProvider
    @ObservationIgnored let githubActionsProvider: GitHubActionsProvider
    @ObservationIgnored public let eventBus: AgentEventBus
    @ObservationIgnored let hookDispatcher: AgentHookDispatcher
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored let isPreviewMode: Bool
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var needsFollowUpRefresh = false
    @ObservationIgnored private var ascCredentialGeneration: UInt64 = 0
    @ObservationIgnored public var onCompletions: (([BuildCompletionEvent]) -> Void)?
    @ObservationIgnored public var onPresentationInvalidated: (() -> Void)?

    private static let preferencesKey = "buildbeacon.preferences.v1"

    public static func savedDisplayMode(defaults: UserDefaults = .standard) -> AppDisplayMode {
        guard let data = defaults.data(forKey: preferencesKey),
              let decoded = try? JSONDecoder().decode(MonitorPreferences.self, from: data) else {
            return .dockOnly
        }
        return decoded.displayMode
    }

    public init(
        keychain: any ASCCredentialStoring = KeychainCredentialStore(),
        ascClient: ASCClient = ASCClient(),
        githubProvider: GitHubChecksProvider = GitHubChecksProvider(),
        githubActionsProvider: GitHubActionsProvider = GitHubActionsProvider(),
        eventBus: AgentEventBus = AgentEventBus(),
        hookDispatcher: AgentHookDispatcher = AgentHookDispatcher(),
        defaults: UserDefaults = .standard,
        previewBuilds: [CloudBuildRun]? = nil,
        previewWatches: [AgentWatchRule]? = nil,
        previewFreshness: [String: ProjectFreshness]? = nil
    ) {
        self.keychain = keychain
        self.ascClient = ascClient
        self.githubProvider = githubProvider
        self.githubActionsProvider = githubActionsProvider
        self.eventBus = eventBus
        self.hookDispatcher = hookDispatcher
        self.defaults = defaults
        self.isPreviewMode = previewBuilds != nil
        self.filter = .all
        self.searchQuery = ""
        self.isRefreshing = false
        self.lastError = nil
        self.isLoadingASCProducts = false
        self.ascProductsError = nil
        self.onCompletions = nil
        self.onPresentationInvalidated = nil
        self.projectHistories = [:]
        self.loadingHistoryProjectIDs = []
        self.historyErrors = [:]
        self.loadingDiagnosticRunIDs = []
        self.buildDetailsByRunID = [:]
        self.loadingDetailRunIDs = []
        self.detailErrors = [:]
        self.isRefreshingBudget = false
        self.availableGitHubRepos = previewBuilds != nil ? SampleBuildFixtures.githubRepoCandidates() : []
        self.isLoadingGitHubRepos = false
        self.githubReposError = nil

        if let data = defaults.data(forKey: Self.preferencesKey),
           let decoded = try? JSONDecoder().decode(MonitorPreferences.self, from: data) {
            self.preferences = decoded
        } else {
            self.preferences = MonitorPreferences()
        }

        if let previewBuilds {
            self.builds = previewBuilds
            self.lastUpdated = Date()
            self.hasASCCredentials = true
            self.ascProducts = Self.deriveASCProducts(from: previewBuilds)
            self.agentWatches = previewWatches ?? []
            self.projectFreshness = previewFreshness ?? FreshnessTracker.applyingFreshRuns(previewBuilds, checkedAt: Date(), existing: [:])
            self.diagnosticsByRunID = SampleBuildFixtures.failureDiagnosticsMap(for: previewBuilds)
            self.computeBudget = SampleBuildFixtures.computeBudgetSnapshot(budgetHours: self.preferences.computeBudgetHours, resetDay: self.preferences.computeBudgetResetDay)
        } else {
            let persisted = eventBus.readSnapshot()
            let initialBuilds = persisted?.builds ?? []
            self.builds = initialBuilds
            self.lastUpdated = persisted?.updatedAt
            self.hasASCCredentials = keychain.load()?.isComplete ?? false
            self.ascProducts = Self.deriveASCProducts(from: initialBuilds)
            self.agentWatches = eventBus.loadWatches()
            self.projectFreshness = FreshnessTracker.seedFromSnapshot(persisted)
            self.diagnosticsByRunID = eventBus.readAllDiagnostics()
            self.computeBudget = persisted?.computeBudget
            self.recalculateLegacyBudgetIfNeeded()
        }
    }

    public var summary: DashboardSummary {
        DashboardSummary.from(runs: builds, freshness: projectFreshness)
    }

    public var isSearching: Bool { !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    public var filteredBuilds: [CloudBuildRun] {
        let stateFiltered: [CloudBuildRun]
        switch filter {
        case .all: stateFiltered = builds
        case .active: stateFiltered = builds.filter(\.state.isActive)
        case .failed: stateFiltered = builds.filter { $0.state == .failed }
        }
        guard isSearching else { return stateFiltered }
        return stateFiltered.filter { build in
            build.matchesSearch(searchQuery, watchedBy: matchingWatches(for: build).map(\.agentLabel))
        }
    }

    public var projectGroups: [ProjectBuildGroup] { ProjectBuildGroup.group(filteredBuilds) }
    public var totalProjectCount: Int { ProjectBuildGroup.group(builds).count }

    public func savePreferences(_ updated: MonitorPreferences) {
        preferences = updated
        if let data = try? JSONEncoder().encode(updated) {
            defaults.set(data, forKey: Self.preferencesKey)
        }
        onPresentationInvalidated?()
    }

    public func loadCredentials() -> ASCCredentials? {
        keychain.load()
    }

    @discardableResult
    public func saveCredentials(_ credentials: ASCCredentials) -> Bool {
        let saved = keychain.save(credentials)
        hasASCCredentials = saved && credentials.isComplete
        if saved {
            ascCredentialGeneration &+= 1
        }
        return saved
    }

    public func clearCredentials() {
        keychain.clear()
        hasASCCredentials = false
        ascProducts = []
        ascProductsError = nil
        ascCredentialGeneration &+= 1
    }

    public func reloadWatches() {
        guard !isPreviewMode else { return }
        agentWatches = eventBus.loadWatches()
    }

    public func removeWatch(id: String) {
        if isPreviewMode {
            agentWatches.removeAll { $0.id == id }
            return
        }
        if let updated = try? eventBus.removeWatch(id: id) {
            agentWatches = updated
        }
    }

    /// Returns cached full run history merged with live polled builds for a project.
    public func historyRuns(for group: ProjectBuildGroup) -> [CloudBuildRun] {
        let cached = projectHistories[group.projectID] ?? []
        return Self.deduplicateAndSortHistory(group.builds + cached)
    }

    public func isLoadingHistory(for projectID: String) -> Bool {
        loadingHistoryProjectIDs.contains(projectID)
    }

    public func loadHistory(for group: ProjectBuildGroup, force: Bool = false) async {
        let projectID = group.projectID
        if isPreviewMode {
            if projectHistories[projectID] == nil || force {
                projectHistories[projectID] = SampleBuildFixtures.projectHistory(projectID: projectID, projectName: group.projectName)
            }
            return
        }
        if !force, projectHistories[projectID] != nil {
            return
        }
        guard !loadingHistoryProjectIDs.contains(projectID) else { return }

        loadingHistoryProjectIDs.insert(projectID)
        historyErrors[projectID] = nil
        let capturedASCGeneration = ascCredentialGeneration
        defer { loadingHistoryProjectIDs.remove(projectID) }

        do {
            let fetched: [CloudBuildRun]
            if group.primarySource == .githubActions {
                fetched = try await fetchGitHubActionsHistory(projectID: projectID, limit: 25)
            } else if group.primarySource == .appStoreConnect, let creds = keychain.load(), creds.isComplete {
                fetched = try await ascClient.fetchProjectBuildRuns(
                    credentials: creds, productID: projectID, productName: group.projectName, appIconURL: group.appIconURL, limit: 25
                )
            } else {
                fetched = try await githubProvider.fetchProjectHistory(
                    repoID: projectID, repoName: group.projectName, branch: group.primaryBranch, commitLimit: 12
                )
            }
            if group.primarySource == .appStoreConnect && capturedASCGeneration != ascCredentialGeneration {
                return
            }
            projectHistories[projectID] = Self.deduplicateAndSortHistory(group.builds + fetched)
            recordHistoryFreshness(projectID: projectID, source: group.primarySource, error: nil)
        } catch {
            if group.primarySource == .appStoreConnect && capturedASCGeneration != ascCredentialGeneration {
                return
            }
            historyErrors[projectID] = error.localizedDescription
            recordHistoryFreshness(projectID: projectID, source: group.primarySource, error: error)
        }
    }

    public func testASCConnection(_ credentials: ASCCredentials) async throws -> Int {
        let products = try await ascClient.fetchDiscoveredProducts(credentials: credentials)
        ascProducts = products
        ascProductsError = nil
        return products.count
    }

    public func startPolling() {
        guard !isPreviewMode, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refresh()
                let seconds = self.summary.activeCount > 0
                    ? max(10, self.preferences.activePollSeconds)
                    : max(15, self.preferences.idlePollSeconds)
                try? await Task.sleep(for: .seconds(seconds))
            }
        }
    }

    public func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    public func refresh() async {
        guard !isPreviewMode else { return }
        if isRefreshing {
            needsFollowUpRefresh = true
            return
        }
        isRefreshing = true
        defer {
            isRefreshing = false
            if needsFollowUpRefresh {
                needsFollowUpRefresh = false
                Task { [weak self] in await self?.refresh() }
            }
        }

        let checkedAt = Date()
        var collected: [CloudBuildRun] = []
        var errors: [String] = []
        var ascError: Error?
        var ghError: Error?
        var ghaError: Error?
        var attemptedAnySource = false

        let ascCredentials = keychain.load()
        let capturedASCGeneration = ascCredentialGeneration
        var ascAttemptWasSuperseded = false
        if preferences.useAppStoreConnect, let creds = ascCredentials, creds.isComplete {
            attemptedAnySource = true
            do {
                let ascRuns = try await ascClient.fetchAllBuildRuns(credentials: creds)
                if capturedASCGeneration == ascCredentialGeneration {
                    collected.append(contentsOf: ascRuns)
                } else {
                    ascAttemptWasSuperseded = true
                    needsFollowUpRefresh = true
                }
            } catch {
                if capturedASCGeneration == ascCredentialGeneration {
                    ascError = error
                    errors.append(error.localizedDescription)
                } else {
                    // Credentials rotated or cleared while this request was in flight; discard late 401/error.
                    ascAttemptWasSuperseded = true
                    needsFollowUpRefresh = true
                }
            }
        }

        if preferences.useGitHubFallback && (collected.isEmpty || !hasASCCredentials) {
            attemptedAnySource = true
            do {
                let ghRuns = try await githubProvider.fetchXcodeCloudRuns(repoLimit: preferences.githubRepoLimit)
                let ascNames = Set(collected.map { $0.projectName.lowercased() })
                collected.append(contentsOf: ghRuns.filter { !ascNames.contains($0.projectName.lowercased()) })
            } catch {
                ghError = error
                errors.append(error.localizedDescription)
            }
        }

        if preferences.useGitHubActions && !preferences.githubActionsRepos.isEmpty {
            attemptedAnySource = true
            let result = await fetchGitHubActionsRefreshRuns()
            collected.append(contentsOf: result.runs)
            if let error = result.error {
                ghaError = error
                errors.append(error.localizedDescription)
            }
        }

        if !attemptedAnySource {
            lastError = "Configure an App Store Connect key, select GitHub Actions repos, or enable GitHub CLI mode in Settings."
            return
        }

        if collected.isEmpty && errors.isEmpty && ascAttemptWasSuperseded {
            return
        }

        if collected.isEmpty && !errors.isEmpty {
            recordRefreshFailure(ascError: ascError, ghError: ghError, ghaError: ghaError, errors: errors, checkedAt: checkedAt)
            return
        }

        // Preserve cached runs for any source that failed during a partial multi-source refresh
        // so those projects stay visible and explicitly marked stale instead of vanishing.
        var mergedRuns = collected
        if ascError != nil || ascAttemptWasSuperseded {
            let cachedASC = builds.filter { $0.source == .appStoreConnect }
            mergedRuns.append(contentsOf: cachedASC)
        }
        if ghaError != nil {
            let cachedGHA = builds.filter { $0.source == .githubActions }
            mergedRuns.append(contentsOf: cachedGHA)
        }

        let sorted = await attachFailureDiagnostics(to: Self.sortRuns(mergedRuns), credentials: ascCredentials, checkedAt: checkedAt)
        let currentWatches = eventBus.loadWatches()
        var completions = BuildTransitionDetector.detectCompletions(previous: builds, current: sorted)

        // Also emit completions for terminal builds matching an active watch that finished after
        // the watch was registered (catches builds that completed between idle polls or across restarts).
        let alreadyCompletedIDs = Set(completions.map(\.build.id))
        let previousTerminalIDs = Set(builds.filter { !$0.state.isActive }.map(\.id))
        for run in sorted where !run.state.isActive && !alreadyCompletedIDs.contains(run.id) && !previousTerminalIDs.contains(run.id) {
            let finishedAt = run.finishedAt ?? run.createdAt
            let matchedWatch = currentWatches.contains { watch in
                watch.matches(run) && finishedAt >= watch.createdAt.addingTimeInterval(-5)
            }
            if matchedWatch {
                completions.append(BuildCompletionEvent(build: run, previousState: .running))
            }
        }

        builds = sorted
        lastUpdated = checkedAt
        lastError = errors.isEmpty ? nil : errors.first
        var updatedFreshness = FreshnessTracker.applyingFreshRuns(collected, checkedAt: checkedAt, existing: projectFreshness)
        let fallbackTimestamp = lastUpdated ?? checkedAt
        if let ascError {
            updatedFreshness = FreshnessTracker.markingSourceStale(
                existing: updatedFreshness,
                builds: sorted,
                source: .appStoreConnect,
                reason: FreshnessTracker.classify(error: ascError),
                errorMessage: ascError.localizedDescription,
                fallbackCheckedAt: fallbackTimestamp
            )
        }
        if let ghaError {
            updatedFreshness = FreshnessTracker.markingSourceStale(
                existing: updatedFreshness,
                builds: sorted,
                source: .githubActions,
                reason: FreshnessTracker.classify(error: ghaError),
                errorMessage: ghaError.localizedDescription,
                fallbackCheckedAt: fallbackTimestamp
            )
        }
        projectFreshness = updatedFreshness
        try? eventBus.writeSnapshot(builds: sorted, updatedAt: checkedAt, projectFreshness: projectFreshness, computeBudget: computeBudget)
        onPresentationInvalidated?()
        agentWatches = currentWatches

        let hasASCCompletion = completions.contains { $0.build.source == .appStoreConnect }
        if !completions.isEmpty {
            if preferences.notifyOnCompletion { onCompletions?(completions) }
            _ = await hookDispatcher.dispatch(completions: completions, bus: eventBus, config: preferences.agentHooks)
            agentWatches = eventBus.loadWatches()
        }
        await refreshComputeBudget(force: hasASCCompletion, now: checkedAt)
    }
}
