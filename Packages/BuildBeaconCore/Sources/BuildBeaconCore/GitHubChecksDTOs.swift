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

    func runProcess(executable: String, arguments: [String]) async throws -> Data {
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

    static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }
}
