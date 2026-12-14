import Foundation

struct GHRepoEntry: Decodable {
    let nameWithOwner: String
    let name: String
    let defaultBranchRef: BranchRef?

    struct BranchRef: Decodable {
        let name: String
    }
}

struct GHCommitRef: Decodable {
    let sha: String
}

struct GHCheckRunsResponse: Decodable {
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
        let output: GHCheckOutput?

        struct GHApp: Decodable {
            let slug: String?
        }

        struct GHCheckOutput: Decodable {
            let title: String?
            let summary: String?
            let text: String?
        }
    }
}

struct GHCheckSuitesResponse: Decodable {
    let check_suites: [GHCheckSuite]

    struct GHCheckSuite: Decodable {
        let id: Int
        let head_branch: String?
        let head_sha: String
        let status: String
        let conclusion: String?
        let created_at: String?
        let updated_at: String?
        let app: GHSuiteApp?
        let head_commit: GHHeadCommit?

        struct GHSuiteApp: Decodable {
            let slug: String?
            let name: String?
        }

        struct GHHeadCommit: Decodable {
            let message: String?
        }
    }
}

extension GitHubChecksProvider {
    static func locateGHExecutable() -> String? {
        let candidates = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    func runProcess(
        executable: String,
        arguments: [String],
        timeout: TimeInterval = 30
    ) async throws -> Data {
        try await ChildCommand.run(executable, arguments: arguments, timeout: timeout)
    }

    static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: raw) { return date }
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: raw)
    }
}
