import Foundation

extension BuildMonitorStore {
    public func diagnostics(for runID: String) -> BuildFailureDiagnostics? {
        diagnosticsByRunID[runID]
    }

    public func isLoadingDiagnostics(for runID: String) -> Bool {
        loadingDiagnosticRunIDs.contains(runID)
    }

    /// Loads or refreshes failure diagnostics for a single failed build run (used when inspecting history rows).
    public func loadDiagnostics(for run: CloudBuildRun, force: Bool = false) async {
        guard run.state == .failed else { return }
        if isPreviewMode {
            if diagnosticsByRunID[run.id] == nil || force {
                diagnosticsByRunID[run.id] = SampleBuildFixtures.failureDiagnostics(for: run)
            }
            return
        }
        if !force, diagnosticsByRunID[run.id] != nil {
            return
        }
        guard !loadingDiagnosticRunIDs.contains(run.id) else { return }

        loadingDiagnosticRunIDs.insert(run.id)
        defer { loadingDiagnosticRunIDs.remove(run.id) }

        let scope = refreshScope
        if let fetched = await fetchDiagnostics(for: run, credentials: keychain.load()),
           scope == refreshScope, !Task.isCancelled, latestRun(matching: run.id, fallback: run).state == .failed {
            diagnosticsByRunID[run.id] = fetched
            try? eventBus.writeDiagnostics(fetched)
            applySummaryToStoredRuns(runID: run.id, summary: fetched.oneLineSummary)
        }
    }

    /// Ensures every failed run in the polled batch has cached diagnostics on disk and a single-line summary.
    /// Retry incomplete disk entries on launch, then throttle even if the provider throws.
    func attachFailureDiagnostics(
        to runs: [CloudBuildRun],
        credentials: ASCCredentials?,
        checkedAt: Date
    ) async -> [CloudBuildRun] {
        let scope = refreshScope
        let failedRuns = runs.filter { $0.state == .failed }
        let uncached = failedRuns.filter { run in
            guard let cached = diagnosticsByRunID[run.id] else { return true }
            guard run.source != .githubChecks, !cached.hasDetails || cached.oneLineSummary == nil else { return false }
            if let last = incompleteDiagnosticRetries[run.id], checkedAt.timeIntervalSince(last) <= 300 { return false }
            incompleteDiagnosticRetries[run.id] = checkedAt
            return true
        }

        if !uncached.isEmpty {
            let fetched = await withTaskGroup(of: (String, BuildFailureDiagnostics?).self) { group in
                for run in uncached {
                    group.addTask { [self] in
                        let diag = await self.fetchDiagnostics(for: run, credentials: credentials, now: checkedAt)
                        return (run.id, diag)
                    }
                }
                var collected: [(String, BuildFailureDiagnostics)] = []
                for await (id, diag) in group {
                    if let diag {
                        collected.append((id, diag))
                    }
                }
                return collected
            }

            guard refreshScope == scope, !Task.isCancelled else { return runs }
            for (id, diag) in fetched {
                diagnosticsByRunID[id] = diag
                if !diag.hasDetails || diag.oneLineSummary == nil { incompleteDiagnosticRetries[id] = checkedAt }
                try? eventBus.writeDiagnostics(diag)
            }
        }

        return runs.map { run in
            guard run.state == .failed else { return run }
            if let summary = diagnosticsByRunID[run.id]?.oneLineSummary, !summary.isEmpty {
                return run.withFailureSummary(summary)
            }
            return run
        }
    }

    private func fetchDiagnostics(
        for run: CloudBuildRun,
        credentials: ASCCredentials?,
        now: Date = Date()
    ) async -> BuildFailureDiagnostics? {
        switch run.source {
        case .appStoreConnect:
            guard let credentials, credentials.isComplete else { return nil }
            return try? await ascClient.fetchFailureDiagnostics(credentials: credentials, for: run, now: now)
        case .githubActions:
            return try? await githubActionsProvider.fetchFailureDiagnostics(for: run, now: now)
        case .githubChecks:
            if let fetched = try? await githubProvider.fetchFailureDiagnostics(for: run, now: now) {
                return fetched
            }
            guard let summary = run.failureSummary, !summary.isEmpty else { return nil }
            return BuildFailureDiagnostics(
                runID: run.id,
                projectName: run.projectName,
                workflowName: run.workflowName,
                buildNumber: run.buildNumber,
                branch: run.branch,
                commitSHA: run.commitSHA,
                webURL: run.webURL,
                fetchedAt: now,
                source: .githubChecks,
                rawSummary: summary
            )
        }
    }

    private func applySummaryToStoredRuns(runID: String, summary: String?) {
        guard let summary, !summary.isEmpty else { return }
        builds = builds.map { $0.id == runID ? $0.withFailureSummary(summary) : $0 }
        for (projectID, runs) in projectHistories {
            if runs.contains(where: { $0.id == runID }) {
                projectHistories[projectID] = runs.map { $0.id == runID ? $0.withFailureSummary(summary) : $0 }
            }
        }
        persistSnapshot()
    }

    func reconcileCaches(with runs: [CloudBuildRun]) {
        let projects = Set(runs.map(\.projectID))
        projectHistories = projectHistories.filter { projects.contains($0.key) }
        historyErrors = historyErrors.filter { projects.contains($0.key) }
        let live = Set(runs.map(\.id))
        let history = projectHistories.values.flatMap { $0 }.filter { !live.contains($0.id) }
        let known = Set(history.map(\.id)).union(live)
        let failed = Set((runs + history).filter { $0.state == .failed }.map(\.id))
        let previous = Dictionary(builds.map { ($0.id, $0.state) }, uniquingKeysWith: { first, _ in first })
        let changed = Set(runs.filter { previous[$0.id] != $0.state }.map(\.id))
        buildDetailsByRunID = buildDetailsByRunID.filter { known.contains($0.key) && !changed.contains($0.key) }
        detailErrors = detailErrors.filter { known.contains($0.key) && !changed.contains($0.key) }
        diagnosticsByRunID = diagnosticsByRunID.filter { failed.contains($0.key) }
        incompleteDiagnosticRetries = incompleteDiagnosticRetries.filter { failed.contains($0.key) }
        guard !isPreviewMode else { return }
        for run in runs where run.state != .failed && previous[run.id] == .failed {
            eventBus.removeDiagnostics(forRunID: run.id)
        }
        eventBus.pruneDiagnostics(keepingRunIDs: failed)
    }
}
