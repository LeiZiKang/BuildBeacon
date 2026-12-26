import Foundation
import Observation

/// Detects builds that transitioned from an active state to a terminal state between polls.
public enum BuildTransitionDetector {
    public static func detectCompletions(
        previous: [CloudBuildRun],
        current: [CloudBuildRun]
    ) -> [BuildCompletionEvent] {
        let prevByID = Dictionary(previous.map { ($0.id, $0.state) }, uniquingKeysWith: { first, _ in first })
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
    public var builds: [CloudBuildRun] {
        didSet {
            if !selectedProjectIDs.isEmpty {
                selectedProjectIDs.formIntersection(builds.map(\.projectID))
            }
        }
    }
    public var selectedProjectIDs: Set<String> = []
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
    @ObservationIgnored var detailRequests: [String: UUID] = [:]
    @ObservationIgnored var incompleteDiagnosticRetries: [String: Date] = [:]
    @ObservationIgnored var productRequest: UUID?
    @ObservationIgnored var budgetRequest: UUID?
    @ObservationIgnored var needsFollowUpRefresh = false
    @ObservationIgnored var ascCredentialGeneration: UInt64 = 0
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

        if previewBuilds == nil, let data = defaults.data(forKey: Self.preferencesKey),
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
            self.recalculateBudgetOnLaunchIfNeeded()
        }
    }

    public var summary: DashboardSummary {
        DashboardSummary.from(runs: builds, freshness: projectFreshness)
    }

    public func savePreferences(_ updated: MonitorPreferences) {
        preferences = updated
        guard !isPreviewMode else { return }
        if let data = try? JSONEncoder().encode(updated) {
            defaults.set(data, forKey: Self.preferencesKey)
        }
        onPresentationInvalidated?()
    }

    public func loadCredentials() -> ASCCredentials? {
        isPreviewMode ? nil : keychain.load()
    }

    @discardableResult
    public func saveCredentials(_ credentials: ASCCredentials) -> Bool {
        guard !isPreviewMode, credentials.isComplete else { return false }
        let previous = keychain.load()
        guard keychain.save(credentials) else { return false }
        hasASCCredentials = true
        invalidateASC(resetUsage: previous?.issuerID != credentials.issuerID)
        return true
    }

    @discardableResult
    public func clearCredentials() -> Bool {
        guard !isPreviewMode, keychain.removeCredentials() else { return false }
        hasASCCredentials = false
        invalidateASC(resetUsage: true)
        return true
    }

    private func invalidateASC(resetUsage: Bool) {
        ascCredentialGeneration &+= 1
        productRequest = nil
        budgetRequest = nil
        isRefreshingBudget = false
        isLoadingASCProducts = false
        ascProducts = []
        ascProductsError = nil
        if resetUsage {
            computeBudget = nil
            try? eventBus.writeComputeUsageCache([:])
            var next = preferences
            next.computeCalibrationAnchor = nil
            next.computeRatio = ComputeBudgetSnapshot.defaultComputeRatio
            savePreferences(next)
            let retained = builds.filter { $0.source != .appStoreConnect }
            reconcileCaches(with: retained)
            builds = retained
            projectFreshness = projectFreshness.filter { $0.value.source != .appStoreConnect }
            persistSnapshot()
            onPresentationInvalidated?()
        }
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
        let liveIDs = Set(group.builds.map(\.id))
        let cached = (projectHistories[group.projectID] ?? []).filter { !liveIDs.contains($0.id) }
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
        let generation = ascCredentialGeneration
        let startedAt = Date()
        func current() -> Bool {
            !Task.isCancelled && (group.primarySource != .appStoreConnect || generation == ascCredentialGeneration)
                && builds.contains { $0.projectID == projectID }
        }
        defer { loadingHistoryProjectIDs.remove(projectID) }

        do {
            let fetched: [CloudBuildRun]
            if group.primarySource == .githubActions {
                fetched = try await fetchGitHubActionsHistory(projectID: projectID, limit: 25)
            } else if group.primarySource == .appStoreConnect {
                guard let creds = keychain.load(), creds.isComplete else { throw ASCJWTError.emptyCredentials }
                fetched = try await ascClient.fetchProjectBuildRuns(
                    credentials: creds, productID: projectID, productName: group.projectName, appIconURL: group.appIconURL, limit: 25
                )
            } else {
                fetched = try await githubProvider.fetchProjectHistory(
                    repoID: projectID, repoName: group.projectName, branch: group.primaryBranch, commitLimit: 12
                )
            }
            guard current() else { return }
            projectHistories[projectID] = Self.deduplicateAndSortHistory(fetched).map { run in
                guard run.state == .failed, run.failureSummary?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false,
                      let summary = diagnosticsByRunID[run.id]?.oneLineSummary else { return run }
                return run.withFailureSummary(summary)
            }
        } catch {
            guard current() else { return }
            historyErrors[projectID] = error.localizedDescription
            if (projectFreshness[projectID]?.lastCheckedAt ?? .distantPast) <= startedAt {
                recordHistoryFreshness(projectID: projectID, source: group.primarySource, error: error)
            }
        }
    }

    public func testASCConnection(_ credentials: ASCCredentials) async throws -> Int {
        if isPreviewMode { return ascProducts.count }
        let generation = ascCredentialGeneration
        let products: [ASCProduct]
        do { products = try await ascClient.fetchDiscoveredProducts(credentials: credentials) }
        catch {
            guard generation == ascCredentialGeneration else { throw CancellationError() }
            throw error
        }
        guard generation == ascCredentialGeneration, !Task.isCancelled else { throw CancellationError() }
        if keychain.load() == credentials {
            ascProducts = products
            ascProductsError = nil
        }
        return products.count
    }

    public func startPolling() {
        guard !isPreviewMode, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                guard let seconds = self?.pollDelay else { return }
                try? await Task.sleep(for: .seconds(seconds))
            }
        }
    }

    private var pollDelay: Int {
        summary.activeCount > 0 ? max(10, preferences.activePollSeconds) : max(15, preferences.idlePollSeconds)
    }

    public func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
}
