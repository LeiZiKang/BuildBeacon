import Foundation

/// GitHub repository candidate discovered via `gh repo list` for Settings › GitHub selection.
public struct GitHubActionsRepoCandidate: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: String { nameWithOwner }
    public let nameWithOwner: String
    public let name: String
    public let isPrivate: Bool
    public let defaultBranch: String?
    public let pushedAt: Date?

    public init(
        nameWithOwner: String,
        name: String,
        isPrivate: Bool = false,
        defaultBranch: String? = nil,
        pushedAt: Date? = nil
    ) {
        self.nameWithOwner = nameWithOwner
        self.name = name
        self.isPrivate = isPrivate
        self.defaultBranch = defaultBranch
        self.pushedAt = pushedAt
    }
}

/// Polls GitHub Actions workflow runs for user-selected repositories via the local authenticated `gh` CLI.
public final class GitHubActionsProvider: Sendable {
    public static let projectIDPrefix = "gha:"
    public static let runIDPrefix = "gha-"

    let processRunner: GitHubChecksProvider

    public init(processRunner: GitHubChecksProvider = GitHubChecksProvider()) {
        self.processRunner = processRunner
    }

    /// Validates and normalizes an `owner/repo` repository slug (also accepts full github.com URLs).
    public static func normalizeRepoSlug(_ raw: String) -> String? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        for prefix in ["https://github.com/", "http://github.com/", "github.com/"] {
            if trimmed.lowercased().hasPrefix(prefix) {
                trimmed = String(trimmed.dropFirst(prefix.count))
                break
            }
        }
        if trimmed.hasSuffix(".git") {
            trimmed = String(trimmed.dropLast(4))
        }
        trimmed = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let parts = trimmed.split(separator: "/")
        guard parts.count == 2 else { return nil }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
        for part in parts {
            guard !part.isEmpty, part != ".", part != "..",
                  part.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
                return nil
            }
        }
        return "\(parts[0])/\(parts[1])"
    }

    public static func projectID(for repoFullName: String) -> String {
        "\(projectIDPrefix)\(repoFullName)"
    }

    public static func repoFullName(fromProjectID projectID: String) -> String {
        if projectID.hasPrefix(projectIDPrefix) {
            return String(projectID.dropFirst(projectIDPrefix.count))
        }
        return projectID
    }

    /// Lists recent GitHub repositories accessible to the authenticated `gh` user for opt-in selection.
    public func fetchAvailableRepos(limit: Int = 50) async throws -> [GitHubActionsRepoCandidate] {
        guard let ghPath = GitHubChecksProvider.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        let data = try await processRunner.runProcess(
            executable: ghPath,
            arguments: [
                "repo", "list",
                "--limit", "\(max(1, min(limit, 100)))",
                "--json", "nameWithOwner,name,isPrivate,defaultBranchRef,pushedAt"
            ]
        )
        return try Self.decodeAvailableRepos(from: data)
    }

    /// Fetches recent GitHub Actions workflow runs for the explicitly selected `owner/repo` list.
    /// Individual repo failures are tolerated unless every requested repository fails.
    public func fetchWorkflowRuns(
        for repos: [String],
        runsPerRepo: Int = 5
    ) async throws -> [CloudBuildRun] {
        let normalized = Self.uniqueNormalizedRepos(repos)
        guard !normalized.isEmpty else { return [] }
        guard let ghPath = GitHubChecksProvider.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }

        enum RepoOutcome: Sendable {
            case success([CloudBuildRun])
            case failure(Error)
        }

        let perPage = max(1, min(runsPerRepo, 30))
        let outcomes = await withTaskGroup(of: RepoOutcome.self) { group in
            for repo in normalized {
                group.addTask { [self] in
                    let path = "repos/\(repo)/actions/runs?per_page=\(perPage)"
                    do {
                        let data = try await self.processRunner.runProcess(executable: ghPath, arguments: ["api", path])
                        let runs = try Self.decodeWorkflowRuns(from: data, repoFullName: repo)
                        return .success(runs)
                    } catch {
                        return .failure(error)
                    }
                }
            }
            var collected: [RepoOutcome] = []
            for await outcome in group {
                collected.append(outcome)
            }
            return collected
        }

        var allRuns: [CloudBuildRun] = []
        var succeeded = 0
        var firstError: Error?
        for outcome in outcomes {
            switch outcome {
            case .success(let runs):
                succeeded += 1
                allRuns.append(contentsOf: runs)
            case .failure(let error):
                if firstError == nil { firstError = error }
            }
        }
        if succeeded == 0, let firstError {
            throw firstError
        }
        return allRuns
    }

    /// Fetches deeper GitHub Actions run history for a single repository in ProjectDetailView.
    public func fetchProjectHistory(
        repoFullName: String,
        limit: Int = 25
    ) async throws -> [CloudBuildRun] {
        guard let normalized = Self.normalizeRepoSlug(repoFullName) else { return [] }
        guard let ghPath = GitHubChecksProvider.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        let perPage = max(1, min(limit, 50))
        let path = "repos/\(normalized)/actions/runs?per_page=\(perPage)"
        let data = try await processRunner.runProcess(executable: ghPath, arguments: ["api", path])
        return try Self.decodeWorkflowRuns(from: data, repoFullName: normalized)
    }

    // MARK: - Testable Decoders

    public static func decodeAvailableRepos(from data: Data) throws -> [GitHubActionsRepoCandidate] {
        let raw = try JSONDecoder().decode([GHARepoItem].self, from: data)
        return raw.map { item in
            GitHubActionsRepoCandidate(
                nameWithOwner: item.nameWithOwner,
                name: item.name,
                isPrivate: item.isPrivate ?? false,
                defaultBranch: item.defaultBranchRef?.name,
                pushedAt: GitHubChecksProvider.parseISO8601(item.pushedAt)
            )
        }
    }

    public static func decodeWorkflowRuns(
        from data: Data,
        repoFullName: String
    ) throws -> [CloudBuildRun] {
        let payload = try JSONDecoder().decode(GHAWorkflowRunsResponse.self, from: data)
        let repoName = repoFullName.split(separator: "/").last.map(String.init) ?? repoFullName
        return payload.workflow_runs.map { raw in
            let state = mapWorkflowState(status: raw.status, conclusion: raw.conclusion)
            let created = GitHubChecksProvider.parseISO8601(raw.created_at) ?? Date()
            let started = GitHubChecksProvider.parseISO8601(raw.run_started_at) ?? (state == .queued ? nil : created)
            let finished = state.isActive ? nil : (GitHubChecksProvider.parseISO8601(raw.updated_at) ?? created)
            let title = cleanFirstLine(raw.display_title) ?? cleanFirstLine(raw.head_commit?.message)
            let workflow = raw.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            return CloudBuildRun(
                id: "\(runIDPrefix)\(raw.id)",
                projectID: projectID(for: repoFullName),
                projectName: repoName,
                workflowName: (workflow?.isEmpty == false ? workflow! : "GitHub Actions"),
                buildNumber: raw.run_number,
                state: state,
                branch: raw.head_branch,
                commitSHA: raw.head_sha,
                commitMessage: title,
                startedAt: started,
                finishedAt: finished,
                createdAt: created,
                webURL: raw.html_url.flatMap(URL.init(string:)),
                source: .githubActions
            )
        }
    }

    private static func uniqueNormalizedRepos(_ repos: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in repos {
            guard let slug = normalizeRepoSlug(raw) else { continue }
            if seen.insert(slug.lowercased()).inserted {
                result.append(slug)
            }
        }
        return result
    }

    private static func mapWorkflowState(status: String?, conclusion: String?) -> BuildState {
        switch (status ?? "").lowercased() {
        case "queued", "requested", "waiting", "pending":
            return .queued
        case "in_progress":
            return .running
        case "completed":
            switch (conclusion ?? "").lowercased() {
            case "success":
                return .succeeded
            case "cancelled", "skipped", "neutral", "stale":
                return .canceled
            default:
                return .failed
            }
        default:
            return .queued
        }
    }

    private static func cleanFirstLine(_ raw: String?) -> String? {
        guard let line = raw?.components(separatedBy: .newlines).first?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !line.isEmpty else {
            return nil
        }
        return line
    }
}

private struct GHARepoItem: Decodable {
    let nameWithOwner: String
    let name: String
    let isPrivate: Bool?
    let pushedAt: String?
    let defaultBranchRef: BranchRef?

    struct BranchRef: Decodable {
        let name: String
    }
}

private struct GHAWorkflowRunsResponse: Decodable {
    let workflow_runs: [GHAWorkflowRun]

    struct GHAWorkflowRun: Decodable {
        let id: Int
        let name: String?
        let display_title: String?
        let run_number: Int?
        let head_branch: String?
        let head_sha: String?
        let status: String?
        let conclusion: String?
        let created_at: String?
        let run_started_at: String?
        let updated_at: String?
        let html_url: String?
        let head_commit: HeadCommit?

        struct HeadCommit: Decodable {
            let message: String?
        }
    }
}
