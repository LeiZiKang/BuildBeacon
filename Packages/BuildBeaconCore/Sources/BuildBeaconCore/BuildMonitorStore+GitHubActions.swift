import Foundation

extension BuildMonitorStore {
    /// Discovers recent GitHub repositories via `gh repo list` for Settings › GitHub opt-in selection.
    public func loadAvailableGitHubRepos(limit: Int = 50) async {
        if isPreviewMode {
            availableGitHubRepos = SampleBuildFixtures.githubRepoCandidates()
            githubReposError = nil
            return
        }
        guard !isLoadingGitHubRepos else { return }
        isLoadingGitHubRepos = true
        githubReposError = nil
        defer { isLoadingGitHubRepos = false }

        do {
            availableGitHubRepos = try await githubActionsProvider.fetchAvailableRepos(limit: limit)
        } catch {
            githubReposError = error.localizedDescription
        }
    }

    public func isTrackingGitHubActionsRepo(_ repoFullName: String) -> Bool {
        let needle = repoFullName.lowercased()
        return preferences.githubActionsRepos.contains { $0.lowercased() == needle }
    }

    public func toggleGitHubActionsRepo(_ repoFullName: String) {
        if isTrackingGitHubActionsRepo(repoFullName) {
            removeGitHubActionsRepo(repoFullName)
        } else {
            _ = addGitHubActionsRepo(repoFullName)
        }
    }

    /// Validates and adds an `owner/repo` slug to the watched GitHub Actions list.
    /// Returns a user-facing validation error string on invalid input, or nil on success.
    @discardableResult
    public func addGitHubActionsRepo(_ raw: String) -> String? {
        guard let normalized = GitHubActionsProvider.normalizeRepoSlug(raw) else {
            return "Enter a valid GitHub repository like owner/repo."
        }
        var updated = preferences
        if !updated.githubActionsRepos.contains(where: { $0.lowercased() == normalized.lowercased() }) {
            updated.githubActionsRepos.append(normalized)
            updated.useGitHubActions = true
            savePreferences(updated)
        }
        return nil
    }

    public func removeGitHubActionsRepo(_ repoFullName: String) {
        let needle = repoFullName.lowercased()
        var updated = preferences
        updated.githubActionsRepos.removeAll { $0.lowercased() == needle }
        savePreferences(updated)
    }

    func fetchGitHubActionsHistory(projectID: String, limit: Int = 25) async throws -> [CloudBuildRun] {
        let repo = GitHubActionsProvider.repoFullName(fromProjectID: projectID)
        return try await githubActionsProvider.fetchProjectHistory(repoFullName: repo, limit: limit)
    }

    func fetchGitHubActionsRefreshRuns() async -> (runs: [CloudBuildRun], error: Error?) {
        guard preferences.useGitHubActions, !preferences.githubActionsRepos.isEmpty else {
            return ([], nil)
        }
        do {
            let runs = try await githubActionsProvider.fetchWorkflowRuns(for: preferences.githubActionsRepos)
            return (runs, nil)
        } catch {
            return ([], error)
        }
    }
}
