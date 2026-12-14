import Foundation

extension BuildMonitorStore {
    public func buildDetail(for runID: String) -> BuildRunDetail? {
        buildDetailsByRunID[runID]
    }

    public func isLoadingDetail(for runID: String) -> Bool {
        loadingDetailRunIDs.contains(runID)
    }

    public func detailError(for runID: String) -> String? {
        detailErrors[runID]
    }

    /// Returns the freshest polled version of a build run if available across live builds or project history.
    public func latestRun(matching runID: String, fallback: CloudBuildRun) -> CloudBuildRun {
        if let live = builds.first(where: { $0.id == runID }) {
            return live
        }
        if let hist = projectHistories[fallback.projectID]?.first(where: { $0.id == runID }) {
            return hist
        }
        return fallback
    }

    /// Loads live or completed step/action/issue details for any build run (running, failed, succeeded, etc.).
    public func loadBuildDetail(for run: CloudBuildRun, force: Bool = false) async {
        if isPreviewMode {
            if buildDetailsByRunID[run.id] == nil || force {
                buildDetailsByRunID[run.id] = SampleBuildFixtures.buildDetail(for: run)
            }
            return
        }
        if !force, !run.state.isActive, buildDetailsByRunID[run.id] != nil {
            return
        }
        let generation = ascCredentialGeneration
        let request = UUID()
        detailRequests[run.id] = request
        func isCurrent() -> Bool {
            !Task.isCancelled && detailRequests[run.id] == request
                && (run.source != .appStoreConnect || generation == ascCredentialGeneration)
                && latestRun(matching: run.id, fallback: run).state == run.state
        }

        loadingDetailRunIDs.insert(run.id)
        detailErrors[run.id] = nil
        defer {
            if detailRequests[run.id] == request {
                detailRequests[run.id] = nil
                loadingDetailRunIDs.remove(run.id)
            }
        }

        do {
            let detail: BuildRunDetail
            switch run.source {
            case .appStoreConnect:
                guard let creds = keychain.load(), creds.isComplete else {
                    detailErrors[run.id] = "Configure an App Store Connect API key in Settings to inspect action details."
                    return
                }
                detail = try await ascClient.fetchBuildDetail(credentials: creds, for: run)
            case .githubActions:
                detail = try await githubActionsProvider.fetchBuildDetail(for: run)
            case .githubChecks:
                detail = try await githubProvider.fetchBuildDetail(for: run)
            }
            guard isCurrent() else { return }
            buildDetailsByRunID[run.id] = detail
        } catch {
            guard isCurrent() else { return }
            detailErrors[run.id] = error.localizedDescription
        }
    }
}
