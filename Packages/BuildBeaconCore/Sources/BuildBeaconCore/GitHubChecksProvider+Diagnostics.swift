import Foundation

extension GitHubChecksProvider {
    /// Fetches detailed check-run output for any GitHub Checks build run.
    public func fetchBuildDetail(
        for run: CloudBuildRun,
        now: Date = Date()
    ) async throws -> BuildRunDetail {
        let diag = try await fetchFailureDiagnostics(for: run, now: now)
        return BuildRunDetail(
            runID: run.id,
            fetchedAt: now,
            source: .githubChecks,
            rawSummary: diag.rawSummary
        )
    }

    /// Fetches detailed check-run output (`title`, `summary`, `text`) for a failed GitHub Checks build.
    public func fetchFailureDiagnostics(
        for run: CloudBuildRun,
        now: Date = Date()
    ) async throws -> BuildFailureDiagnostics {
        guard let ghPath = Self.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        guard run.id.hasPrefix("gh-"), !run.id.hasPrefix("gh-suite-") else {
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
                rawSummary: run.failureSummary
            )
        }

        let numericID = String(run.id.dropFirst(3))
        let path = "repos/\(run.projectID)/check-runs/\(numericID)"
        let data = try await runProcess(executable: ghPath, arguments: ["api", path])
        return try Self.decodeCheckRunDiagnostics(from: data, run: run, now: now)
    }

    public static func decodeCheckRunDiagnostics(
        from data: Data,
        run: CloudBuildRun,
        now: Date = Date()
    ) throws -> BuildFailureDiagnostics {
        let checkRun = try JSONDecoder().decode(GHCheckRunsResponse.GHCheckRun.self, from: data)
        let parts = [
            cleanOutput(checkRun.output?.title),
            cleanOutput(checkRun.output?.summary),
            cleanOutput(checkRun.output?.text)
        ].compactMap { $0 }

        let combined = parts.isEmpty ? run.failureSummary : parts.joined(separator: "\n\n")
        return BuildFailureDiagnostics(
            runID: run.id,
            projectName: run.projectName,
            workflowName: run.workflowName,
            buildNumber: run.buildNumber,
            branch: run.branch,
            commitSHA: run.commitSHA,
            webURL: run.webURL ?? checkRun.details_url.flatMap(URL.init(string:)),
            fetchedAt: now,
            source: .githubChecks,
            rawSummary: combined
        )
    }

    static func extractOneLineSummary(from output: GHCheckRunsResponse.GHCheckRun.GHCheckOutput?) -> String? {
        guard let output else { return nil }
        for candidate in [output.title, output.summary] {
            if let cleaned = cleanOutput(candidate) {
                let firstLine = cleaned.components(separatedBy: .newlines).first ?? cleaned
                guard !firstLine.isEmpty else { continue }
                return firstLine.count > 140 ? String(firstLine.prefix(139)) + "…" : firstLine
            }
        }
        return nil
    }

    private static func cleanOutput(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
