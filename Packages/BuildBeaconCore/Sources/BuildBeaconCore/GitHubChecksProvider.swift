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
/// and extracts Xcode Cloud check-runs without requiring an App Store Connect `.p8` key.
public final class GitHubChecksProvider: Sendable {
    public init() {}

    public func fetchXcodeCloudRuns(repoLimit: Int = 15) async throws -> [CloudBuildRun] {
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
                    let branch = repo.defaultBranchRef?.name ?? "main"
                    let path = "repos/\(repo.nameWithOwner)/commits/\(branch)/check-runs?per_page=20"
                    guard let data = try? await self.runProcess(executable: ghPath, arguments: ["api", path]),
                          let runs = try? Self.decodeCheckRuns(from: data, repoName: repo.name, repoID: repo.nameWithOwner, branch: branch) else {
                        return []
                    }
                    return runs
                }
            }
            var result: [CloudBuildRun] = []
            for await runs in group {
                result.append(contentsOf: runs)
            }
            return result
        }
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
                    source: .githubChecks
                )
            }
    }

    private static func mapCheckState(status: String, conclusion: String?) -> BuildState {
        switch status.lowercased() {
        case "queued", "waiting", "pending":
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

    private static func locateGHExecutable() -> String? {
        let candidates = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private func runProcess(executable: String, arguments: [String]) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments

            let stdout = Pipe()
            let stderr = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr

            process.terminationHandler = { proc in
                let outData = stdout.fileHandleForReading.readDataToEndOfFile()
                if proc.terminationStatus == 0 {
                    continuation.resume(returning: outData)
                } else {
                    let errData = stderr.fileHandleForReading.readDataToEndOfFile()
                    let msg = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "exit \(proc.terminationStatus)"
                    continuation.resume(throwing: GitHubChecksError.commandFailed(msg))
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }
}

private struct GHRepoEntry: Decodable {
    let nameWithOwner: String
    let name: String
    let defaultBranchRef: BranchRef?

    struct BranchRef: Decodable {
        let name: String
    }
}

private struct GHCheckRunsResponse: Decodable {
    let check_runs: [GHCheckRun]

    struct GHCheckRun: Decodable {
        let id: Int
        let name: String
        let head_sha: String
        let status: String
        let conclusion: String?
        let started_at: String?
        let completed_at: String?
        let details_url: String?
        let app: GHApp?

        struct GHApp: Decodable {
            let slug: String?
        }
    }
}
