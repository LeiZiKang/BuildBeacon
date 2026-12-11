import Foundation

extension BuildMonitorStore {
    public func freshness(for projectID: String) -> ProjectFreshness? {
        projectFreshness[projectID]
    }

    public var hasAuthExpired: Bool {
        summary.hasAuthExpiration
    }

    public func matchingWatches(for build: CloudBuildRun) -> [AgentWatchRule] {
        agentWatches.filter { $0.matches(build) }
    }

    public func sendTestAgentEvent() async -> HookDispatchSummary {
        await hookDispatcher.sendTestEvent(bus: eventBus, config: preferences.agentHooks)
    }

    func recordRefreshFailure(
        ascError: Error?,
        ghError: Error?,
        ghaError: Error? = nil,
        errors: [String],
        checkedAt: Date
    ) {
        var updatedFreshness = projectFreshness
        let fallbackTimestamp = lastUpdated ?? checkedAt
        if let ascError {
            updatedFreshness = FreshnessTracker.markingSourceStale(
                existing: updatedFreshness,
                builds: builds,
                source: .appStoreConnect,
                reason: FreshnessTracker.classify(error: ascError),
                errorMessage: ascError.localizedDescription,
                fallbackCheckedAt: fallbackTimestamp
            )
        }
        if let ghError {
            updatedFreshness = FreshnessTracker.markingSourceStale(
                existing: updatedFreshness,
                builds: builds,
                source: .githubChecks,
                reason: FreshnessTracker.classify(error: ghError),
                errorMessage: ghError.localizedDescription,
                fallbackCheckedAt: fallbackTimestamp
            )
        }
        if let ghaError {
            updatedFreshness = FreshnessTracker.markingSourceStale(
                existing: updatedFreshness,
                builds: builds,
                source: .githubActions,
                reason: FreshnessTracker.classify(error: ghaError),
                errorMessage: ghaError.localizedDescription,
                fallbackCheckedAt: fallbackTimestamp
            )
        }
        projectFreshness = updatedFreshness
        lastError = errors.first
        try? eventBus.writeSnapshot(
            builds: builds,
            updatedAt: lastUpdated ?? checkedAt,
            projectFreshness: updatedFreshness
        )
        onPresentationInvalidated?()
    }

    func recordHistoryFreshness(projectID: String, source: BuildDataSource, error: Error?) {
        if let error {
            let reason = FreshnessTracker.classify(error: error)
            guard reason == .authExpired else { return }
            let prevChecked = projectFreshness[projectID]?.lastCheckedAt ?? lastUpdated ?? Date()
            projectFreshness[projectID] = ProjectFreshness(
                projectID: projectID,
                lastCheckedAt: prevChecked,
                source: source,
                staleReason: reason,
                errorMessage: error.localizedDescription
            )
            onPresentationInvalidated?()
        } else {
            projectFreshness[projectID] = ProjectFreshness(
                projectID: projectID,
                lastCheckedAt: Date(),
                source: source,
                staleReason: nil,
                errorMessage: nil
            )
            onPresentationInvalidated?()
        }
    }

    public static func previewActive(now: Date = Date()) -> BuildMonitorStore {
        let sampleWatch = AgentWatchRule(
            id: "watch-demo-1",
            agentLabel: "Coding Agent · Markdown Sync",
            project: "Kestrel Notes",
            branch: "main",
            commitPrefix: "a91f4c2"
        )
        let builds = SampleBuildFixtures.activeBoard(now: now)
        let freshness = previewFreshnessMap(
            for: builds,
            offsetsByProject: [
                "proj-kestrel": -14,
                "proj-vesper": -28,
                "proj-harbor": -46
            ],
            now: now,
            staleReason: nil
        )
        return BuildMonitorStore(
            previewBuilds: builds,
            previewWatches: [sampleWatch],
            previewFreshness: freshness
        )
    }

    public static func previewAllClear(now: Date = Date()) -> BuildMonitorStore {
        let builds = SampleBuildFixtures.allClearBoard(now: now)
        let freshness = previewFreshnessMap(
            for: builds,
            offsetsByProject: [
                "proj-kestrel": -18,
                "proj-vesper": -35,
                "proj-harbor": -52
            ],
            now: now,
            staleReason: nil
        )
        return BuildMonitorStore(
            previewBuilds: builds,
            previewFreshness: freshness
        )
    }

    public static func previewStaleAuthExpired(now: Date = Date()) -> BuildMonitorStore {
        let builds = SampleBuildFixtures.allClearBoard(now: now)
        let authError = "App Store Connect HTTP 401: The API key token was rejected or revoked."
        let freshness = previewFreshnessMap(
            for: builds,
            offsetsByProject: [
                "proj-kestrel": -840,
                "proj-drift": -960
            ],
            defaultOffset: -900,
            now: now,
            staleReason: .authExpired,
            errorMessage: authError
        )
        let store = BuildMonitorStore(
            previewBuilds: builds,
            previewFreshness: freshness
        )
        store.lastUpdated = now.addingTimeInterval(-840)
        store.lastError = authError
        return store
    }

    private static func previewFreshnessMap(
        for builds: [CloudBuildRun],
        offsetsByProject: [String: TimeInterval],
        defaultOffset: TimeInterval = -30,
        now: Date,
        staleReason: StaleReason?,
        errorMessage: String? = nil
    ) -> [String: ProjectFreshness] {
        var map: [String: ProjectFreshness] = [:]
        for group in ProjectBuildGroup.group(builds) {
            let offset = offsetsByProject[group.projectID] ?? defaultOffset
            map[group.projectID] = ProjectFreshness(
                projectID: group.projectID,
                lastCheckedAt: now.addingTimeInterval(offset),
                source: group.primarySource,
                staleReason: staleReason,
                errorMessage: errorMessage
            )
        }
        return map
    }

    public nonisolated static func deduplicateAndSortHistory(_ runs: [CloudBuildRun]) -> [CloudBuildRun] {
        var byID: [String: CloudBuildRun] = [:]
        for run in runs {
            if let existing = byID[run.id] {
                if existing.commitMessage == nil && run.commitMessage != nil {
                    byID[run.id] = run
                }
            } else {
                byID[run.id] = run
            }
        }
        return byID.values.sorted { lhs, rhs in
            if lhs.state.isActive != rhs.state.isActive {
                return lhs.state.isActive
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    static func deriveASCProducts(from runs: [CloudBuildRun]) -> [ASCProduct] {
        var byID: [String: ASCProduct] = [:]
        for run in runs where run.source == .appStoreConnect {
            if byID[run.projectID] == nil {
                byID[run.projectID] = ASCProduct(
                    id: run.projectID,
                    name: run.projectName,
                    appIconURL: run.appIconURL
                )
            }
        }
        return byID.values.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    public static func sortRuns(_ runs: [CloudBuildRun]) -> [CloudBuildRun] {
        runs.sorted { lhs, rhs in
            if lhs.state.isActive != rhs.state.isActive {
                return lhs.state.isActive
            }
            if lhs.state.isActive && lhs.state.sortPriority != rhs.state.sortPriority {
                return lhs.state.sortPriority < rhs.state.sortPriority
            }
            return lhs.createdAt > rhs.createdAt
        }
    }
}
