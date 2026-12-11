import Foundation

public enum GitHubChecksError: Error, LocalizedError {
    case ghNotInstalled
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .ghNotInstalled:
            return "GitHub CLI (gh) was not found. Install it with Homebrew (`brew install gh`) or configure App Store Connect API."
        case .commandFailed(let detail):
            return "GitHub check-runs lookup failed: \(detail)"
        }
    }
}

/// Zero-config fallback provider that queries recent GitHub repositories via the local `gh` CLI
/// and extracts Xcode Cloud check-runs and verified queued check-suites without requiring an ASC `.p8` key.
public final class GitHubChecksProvider: Sendable {
    /// Maximum age for an empty `queued` check-suite (0 check-runs) on a proven Xcode Cloud repo
    /// before treating it as an ignored commit (e.g. docs-only push) and falling back to parent runs.
    public static let queuedSuiteMaxAge: TimeInterval = 15 * 60

    public init() {}

    public func fetchXcodeCloudRuns(repoLimit: Int = 15, now: Date = Date()) async throws -> [CloudBuildRun] {
        guard let ghPath = Self.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }

        let repoJSON = try await runProcess(
            executable: ghPath,
            arguments: [
                "repo", "list",
                "--limit", "\(repoLimit)",
                "--json", "nameWithOwner,name,defaultBranchRef,pushedAt"
            ]
        )

        let repos = try JSONDecoder().decode([GHRepoEntry].self, from: repoJSON)
        let activeRepos = repos.filter { $0.defaultBranchRef?.name != nil }
        guard !activeRepos.isEmpty else { return [] }

        return await withTaskGroup(of: [CloudBuildRun].self) { group in
            for repo in activeRepos {
                group.addTask { [self] in
                    await self.fetchRunsForRepo(ghPath: ghPath, repo: repo, now: now)
                }
            }
            var result: [CloudBuildRun] = []
            for await runs in group {
                result.append(contentsOf: runs)
            }
            return result
        }
    }

    /// Fetches deeper Xcode Cloud run history for a single GitHub repository across recent commits.
    public func fetchProjectHistory(
        repoID: String,
        repoName: String,
        branch: String = "main",
        commitLimit: Int = 12,
        now: Date = Date()
    ) async throws -> [CloudBuildRun] {
        guard let ghPath = Self.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        let repo = GHRepoEntry(
            nameWithOwner: repoID,
            name: repoName,
            defaultBranchRef: GHRepoEntry.BranchRef(name: branch)
        )
        let commitsPath = "repos/\(repoID)/commits?sha=\(branch)&per_page=\(max(1, min(commitLimit, 25)))"
        let commitsData = try await runProcess(executable: ghPath, arguments: ["api", commitsPath])
        let commits = try JSONDecoder().decode([GHCommitRef].self, from: commitsData)
        guard !commits.isEmpty else { return [] }

        return await withTaskGroup(of: [CloudBuildRun].self) { group in
            for (index, commit) in commits.enumerated() {
                group.addTask { [self] in
                    let snap = await self.fetchSnapshotForRef(
                        ghPath: ghPath,
                        repo: repo,
                        ref: commit.sha,
                        branchLabel: branch
                    )
                    return Self.mergeCheckRunsAndSuites(
                        runs: snap.runs,
                        suites: index == 0 ? snap.suites : [],
                        hasHistoricalRuns: index == 0 || !snap.runs.isEmpty,
                        now: now
                    )
                }
            }
            var collected: [CloudBuildRun] = []
            for await runs in group {
                collected.append(contentsOf: runs)
            }
            return BuildMonitorStore.deduplicateAndSortHistory(collected)
        }
    }

    private func fetchRunsForRepo(ghPath: String, repo: GHRepoEntry, now: Date) async -> [CloudBuildRun] {
        let branch = repo.defaultBranchRef?.name ?? "main"
        let headSnapshot = await fetchSnapshotForRef(
            ghPath: ghPath,
            repo: repo,
            ref: branch,
            branchLabel: branch
        )

        // Happy path: HEAD already has real Xcode Cloud check-runs.
        if !headSnapshot.runs.isEmpty {
            return Self.mergeCheckRunsAndSuites(
                runs: headSnapshot.runs,
                suites: headSnapshot.suites,
                hasHistoricalRuns: true,
                now: now
            )
        }

        // GitHub installs an empty `queued` xcode-cloud check_suite (0 check-runs) on every push
        // to every repo when the Xcode Cloud GitHub App has account-wide access — even repos with
        // no Xcode Cloud workflows at all. Verify recent parent commits have real Xcode Cloud runs
        // before trusting an empty queued suite or keeping the project card visible.
        let commitsPath = "repos/\(repo.nameWithOwner)/commits?sha=\(branch)&per_page=4"
        guard let commitsData = try? await runProcess(executable: ghPath, arguments: ["api", commitsPath]),
              let commits = try? JSONDecoder().decode([GHCommitRef].self, from: commitsData) else {
            return []
        }

        var historicalRuns: [CloudBuildRun] = []
        for commit in commits.dropFirst() {
            let parent = await fetchSnapshotForRef(
                ghPath: ghPath,
                repo: repo,
                ref: commit.sha,
                branchLabel: branch
            )
            if !parent.runs.isEmpty {
                historicalRuns = Self.mergeCheckRunsAndSuites(
                    runs: parent.runs,
                    suites: parent.suites,
                    hasHistoricalRuns: true,
                    now: now
                )
                break
            }
        }

        guard !historicalRuns.isEmpty else {
            // No real Xcode Cloud check-runs on HEAD or recent parents -> non-Xcode-Cloud repo.
            return []
        }

        // Proven Xcode Cloud repo: include fresh queued/in-progress HEAD suite on top of recent runs.
        return Self.mergeCheckRunsAndSuites(
            runs: historicalRuns,
            suites: headSnapshot.suites,
            hasHistoricalRuns: true,
            now: now
        )
    }

    private func fetchSnapshotForRef(
        ghPath: String,
        repo: GHRepoEntry,
        ref: String,
        branchLabel: String
    ) async -> (runs: [CloudBuildRun], suites: [CloudBuildRun]) {
        let runsPath = "repos/\(repo.nameWithOwner)/commits/\(ref)/check-runs?per_page=20"
        let suitesPath = "repos/\(repo.nameWithOwner)/commits/\(ref)/check-suites?per_page=10"

        async let runsData = try? runProcess(executable: ghPath, arguments: ["api", runsPath])
        async let suitesData = try? runProcess(executable: ghPath, arguments: ["api", suitesPath])

        let decodedRuns: [CloudBuildRun]
        if let data = await runsData,
           let parsed = try? Self.decodeCheckRuns(
            from: data,
            repoName: repo.name,
            repoID: repo.nameWithOwner,
            branch: branchLabel
           ) {
            decodedRuns = parsed
        } else {
            decodedRuns = []
        }

        let decodedSuites: [CloudBuildRun]
        if let data = await suitesData,
           let parsed = try? Self.decodeCheckSuites(
            from: data,
            repoName: repo.name,
            repoID: repo.nameWithOwner,
            branch: branchLabel
           ) {
            decodedSuites = parsed
        } else {
            decodedSuites = []
        }

        return (decodedRuns, decodedSuites)
    }

    public static func decodeCheckRuns(
        from data: Data,
        repoName: String,
        repoID: String,
        branch: String
    ) throws -> [CloudBuildRun] {
        let payload = try JSONDecoder().decode(GHCheckRunsResponse.self, from: data)
        return payload.check_runs
            .filter { run in
                let isAppleCloud = (run.details_url ?? "").contains("appstoreconnect.apple.com")
                let isXcodeCloudApp = (run.app?.slug ?? "").contains("xcode-cloud")
                return isAppleCloud || isXcodeCloudApp
            }
            .map { run in
                let started = parseISO8601(run.started_at)
                let finished = parseISO8601(run.completed_at)
                let state = mapCheckState(status: run.status, conclusion: run.conclusion)
                let failureSummary = state == .failed
                    ? Self.extractOneLineSummary(from: run.output)
                    : nil
                return CloudBuildRun(
                    id: "gh-\(run.id)",
                    projectID: repoID,
                    projectName: repoName,
                    workflowName: run.name,
                    buildNumber: nil,
                    state: state,
                    branch: branch,
                    commitSHA: run.head_sha,
                    commitMessage: nil,
                    startedAt: started,
                    finishedAt: finished,
                    createdAt: started ?? Date(),
                    webURL: run.details_url.flatMap(URL.init(string:)),
                    source: .githubChecks,
                    failureSummary: failureSummary
                )
            }
    }

    public static func decodeCheckSuites(
        from data: Data,
        repoName: String,
        repoID: String,
        branch: String
    ) throws -> [CloudBuildRun] {
        let payload = try JSONDecoder().decode(GHCheckSuitesResponse.self, from: data)
        return payload.check_suites
            .filter { suite in
                let slug = (suite.app?.slug ?? "").lowercased()
                let name = (suite.app?.name ?? "").lowercased()
                return slug.contains("xcode-cloud") || name.contains("xcode cloud")
            }
            .map { suite in
                let created = parseISO8601(suite.created_at) ?? Date()
                let updated = parseISO8601(suite.updated_at)
                let state = mapCheckState(status: suite.status, conclusion: suite.conclusion)
                let firstLine = suite.head_commit?.message?
                    .components(separatedBy: .newlines)
                    .first?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let checksURL = URL(string: "https://github.com/\(repoID)/commit/\(suite.head_sha)/checks")
                return CloudBuildRun(
                    id: "gh-suite-\(suite.id)",
                    projectID: repoID,
                    projectName: repoName,
                    workflowName: "\(repoName) · Xcode Cloud",
                    buildNumber: nil,
                    state: state,
                    branch: suite.head_branch ?? branch,
                    commitSHA: suite.head_sha,
                    commitMessage: firstLine?.isEmpty == true ? nil : firstLine,
                    startedAt: state == .queued ? nil : created,
                    finishedAt: state.isActive ? nil : (updated ?? created),
                    createdAt: created,
                    webURL: checksURL,
                    source: .githubChecks
                )
            }
    }

    /// Merges check-runs with check-suites so fresh queued Xcode Cloud suites on proven Xcode Cloud
    /// repositories appear immediately before GitHub creates check-runs, while ignoring phantom
    /// account-wide stub suites on non-Xcode-Cloud repos or stale ignored doc commits.
    public static func mergeCheckRunsAndSuites(
        runs: [CloudBuildRun],
        suites: [CloudBuildRun],
        hasHistoricalRuns: Bool = false,
        now: Date = Date()
    ) -> [CloudBuildRun] {
        let suiteMessageBySHA = Dictionary(
            suites.compactMap { suite -> (String, String)? in
                guard let sha = suite.commitSHA, let msg = suite.commitMessage, !msg.isEmpty else { return nil }
                return (sha, msg)
            },
            uniquingKeysWith: { first, _ in first }
        )

        let enrichedRuns = runs.map { run -> CloudBuildRun in
            guard run.commitMessage == nil,
                  let sha = run.commitSHA,
                  let message = suiteMessageBySHA[sha] else {
                return run
            }
            return CloudBuildRun(
                id: run.id,
                projectID: run.projectID,
                projectName: run.projectName,
                workflowName: run.workflowName,
                buildNumber: run.buildNumber,
                state: run.state,
                branch: run.branch,
                commitSHA: run.commitSHA,
                commitMessage: message,
                startedAt: run.startedAt,
                finishedAt: run.finishedAt,
                createdAt: run.createdAt,
                webURL: run.webURL,
                source: run.source,
                appIconURL: run.appIconURL,
                failureSummary: run.failureSummary
            )
        }

        guard hasHistoricalRuns || !enrichedRuns.isEmpty else {
            return []
        }

        let shasCoveredByRuns = Set(enrichedRuns.compactMap(\.commitSHA))
        let activeSHAsCoveredByRuns = Set(enrichedRuns.filter(\.state.isActive).compactMap(\.commitSHA))

        let syntheticSuites = suites.filter { suite in
            guard suite.state.isActive else { return false }
            if suite.state == .queued {
                let age = now.timeIntervalSince(suite.createdAt)
                if age > queuedSuiteMaxAge {
                    return false
                }
            }
            guard let sha = suite.commitSHA else { return true }
            if !shasCoveredByRuns.contains(sha) {
                return true
            }
            return !activeSHAsCoveredByRuns.contains(sha)
        }

        return syntheticSuites + enrichedRuns
    }

    private static func mapCheckState(status: String, conclusion: String?) -> BuildState {
        switch status.lowercased() {
        case "queued", "waiting", "pending", "requested":
            return .queued
        case "in_progress":
            return .running
        case "completed":
            switch conclusion?.lowercased() {
            case "success":
                return .succeeded
            case "cancelled", "skipped", "neutral":
                return .canceled
            default:
                return .failed
            }
        default:
            return .queued
        }
    }
}
