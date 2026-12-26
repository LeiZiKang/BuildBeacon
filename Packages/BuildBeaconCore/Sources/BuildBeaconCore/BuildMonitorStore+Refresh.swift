import Foundation

struct RefreshScope: Equatable {
    let generation: UInt64
    let asc: Bool
    let checks: Bool
    let limit: Int
    let repos: [String]

    init(_ preferences: MonitorPreferences, generation: UInt64) {
        self.generation = generation
        asc = preferences.useAppStoreConnect
        checks = preferences.useGitHubFallback
        limit = preferences.githubRepoLimit
        repos = preferences.useGitHubActions ? preferences.githubActionsRepos : []
    }
}

struct PollResult {
    var batches: [BuildDataSource: ProviderBatch] = [:]
    var errors: [BuildDataSource: Error] = [:]
    var fresh: [CloudBuildRun] {
        var seen = Set<String>()
        return batches.values.flatMap(\.runs).filter { seen.insert($0.id).inserted }
    }
    var succeeded: Bool { batches.values.contains { $0.successes > 0 || $0.failures.isEmpty } }
    var message: String? {
        if batches.isEmpty && errors.isEmpty {
            return "Configure Xcode Cloud or select GitHub Actions repositories in Settings."
        }
        for source in [BuildDataSource.appStoreConnect, .githubChecks, .githubActions] {
            if let error = errors[source] { return error.localizedDescription }
            if let failures = batches[source]?.failures, let id = failures.keys.sorted().first, let error = failures[id] {
                return "\(id) · \(error.localizedDescription)"
            }
        }
        return nil
    }

    private func failure(_ run: CloudBuildRun) -> Error? {
        errors[run.source] ?? batches[run.source]?.failures[run.projectID]
    }

    func retained(from previous: [CloudBuildRun], scope: RefreshScope) -> [CloudBuildRun] {
        let tracked = Set(scope.repos.map { GitHubActionsProvider.projectID(for: $0).lowercased() })
        let freshIDs = Set(fresh.map(\.id))
        return previous.filter {
            failure($0) != nil && !freshIDs.contains($0.id)
                && ($0.source != .githubActions || tracked.contains($0.projectID.lowercased()))
        }
    }

    func freshness(for retained: [CloudBuildRun], existing: [String: ProjectFreshness],
                   previous: Date?, checkedAt: Date) -> [String: ProjectFreshness] {
        var map = FreshnessTracker.applyingFreshRuns(fresh, checkedAt: checkedAt, existing: [:])
        for run in retained {
            guard let error = failure(run) else { continue }
            map[run.projectID] = ProjectFreshness(
                projectID: run.projectID, lastCheckedAt: existing[run.projectID]?.lastCheckedAt ?? previous ?? checkedAt,
                source: run.source, staleReason: FreshnessTracker.classify(error: error),
                errorMessage: error.localizedDescription
            )
        }
        return map
    }
}

extension BuildMonitorStore {
    var refreshScope: RefreshScope { RefreshScope(preferences, generation: ascCredentialGeneration) }

    func persistSnapshot() {
        guard !isPreviewMode else { return }
        do {
            try eventBus.writeSnapshot(builds: builds, updatedAt: lastUpdated ?? Date(),
                                       projectFreshness: projectFreshness, computeBudget: computeBudget)
        } catch {
            lastError = "Snapshot write failed: \(error.localizedDescription)"
        }
    }

    public func refresh() async {
        guard !isPreviewMode, !Task.isCancelled else { return }
        if isRefreshing {
            needsFollowUpRefresh = true
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        repeat {
            needsFollowUpRefresh = false
            let scope = refreshScope
            await poll(scope)
            if scope != refreshScope { needsFollowUpRefresh = true }
        } while needsFollowUpRefresh && !Task.isCancelled
    }

    private func poll(_ scope: RefreshScope) async {
        let checkedAt = Date()
        let credentials = scope.asc ? keychain.load() : nil
        var result = PollResult()
        if let credentials, credentials.isComplete {
            do { result.batches[.appStoreConnect] = try await ascClient.pollProducts(credentials: credentials) }
            catch { result.errors[.appStoreConnect] = error }
        }
        guard scope == refreshScope, !Task.isCancelled else { return }
        let ascReturnedEmpty = result.errors[.appStoreConnect] == nil && result.fresh.isEmpty
            && result.batches[.appStoreConnect]?.failures.isEmpty != false
        if scope.checks && (!(credentials?.isComplete ?? false) || ascReturnedEmpty) {
            do { result.batches[.githubChecks] = try await githubProvider.pollChecks(repoLimit: scope.limit, now: checkedAt) }
            catch { result.errors[.githubChecks] = error }
        }
        guard scope == refreshScope, !Task.isCancelled else { return }
        if !scope.repos.isEmpty {
            do { result.batches[.githubActions] = try await githubActionsProvider.pollRepositories(scope.repos) }
            catch { result.errors[.githubActions] = error }
        }
        guard scope == refreshScope, !Task.isCancelled else { return }
        let fresh = await attachFailureDiagnostics(to: Self.sortRuns(result.fresh), credentials: credentials, checkedAt: checkedAt)
        guard scope == refreshScope, !Task.isCancelled else { return }
        let currentWatches = eventBus.loadWatches()
        var completions = BuildTransitionDetector.detectCompletions(previous: builds, current: fresh)

        // Also emit completions for terminal builds matching an active watch that finished after
        // the watch was registered (catches builds that completed between idle polls or across restarts).
        let alreadyCompletedIDs = Set(completions.map(\.build.id))
        let previousTerminalIDs = Set(builds.filter { !$0.state.isActive }.map(\.id))
        for run in fresh where !run.state.isActive && !alreadyCompletedIDs.contains(run.id) && !previousTerminalIDs.contains(run.id) {
            let finishedAt = run.finishedAt ?? run.createdAt
            let matchedWatch = currentWatches.contains { watch in
                watch.matches(run) && finishedAt >= watch.createdAt.addingTimeInterval(-5)
            }
            if matchedWatch {
                completions.append(BuildCompletionEvent(build: run, previousState: .running))
            }
        }

        let retained = result.retained(from: builds, scope: scope)
        let merged = Self.sortRuns(fresh + retained)
        let nextFreshness = result.freshness(for: retained, existing: projectFreshness,
                                             previous: lastUpdated, checkedAt: checkedAt)
        reconcileCaches(with: merged)
        builds = merged
        projectFreshness = nextFreshness
        if result.succeeded { lastUpdated = checkedAt }
        lastError = result.message
        persistSnapshot()
        onPresentationInvalidated?()
        agentWatches = currentWatches

        let hasASCCompletion = completions.contains { $0.build.source == .appStoreConnect }
        if !completions.isEmpty {
            if preferences.notifyOnCompletion { onCompletions?(completions) }
            _ = await hookDispatcher.dispatch(completions: completions, bus: eventBus, config: preferences.agentHooks)
            agentWatches = eventBus.loadWatches()
        }
        guard !Task.isCancelled, result.succeeded else { return }
        await refreshComputeBudget(force: hasASCCompletion, now: checkedAt)
    }
}
