import Foundation

extension GitHubActionsProvider {
    /// Fetches live or completed job & step details (plus failed logs when failed) for any GitHub Actions run.
    public func fetchBuildDetail(
        for run: CloudBuildRun,
        now: Date = Date()
    ) async throws -> BuildRunDetail {
        guard let ghPath = GitHubChecksProvider.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        guard run.id.hasPrefix(Self.runIDPrefix) else {
            return BuildRunDetail(runID: run.id, fetchedAt: now, source: .githubActions, rawSummary: run.failureSummary)
        }

        let numericID = String(run.id.dropFirst(Self.runIDPrefix.count))
        let repo = Self.repoFullName(fromProjectID: run.projectID)
        let jobsPath = "repos/\(repo)/actions/runs/\(numericID)/jobs?per_page=30"

        async let jobsData = processRunner.runProcess(executable: ghPath, arguments: ["api", jobsPath])
        async let logData: Data? = run.state == .failed
            ? (try? processRunner.runProcess(executable: ghPath, arguments: ["run", "view", numericID, "--repo", repo, "--log-failed"]))
            : nil

        let rawJobs = try await jobsData
        let rawLogText = (await logData).flatMap { String(data: $0, encoding: .utf8) }
        return try Self.decodeJobsDetail(from: rawJobs, run: run, failedLogText: rawLogText, now: now)
    }

    public static func decodeJobsDetail(
        from data: Data,
        run: CloudBuildRun,
        failedLogText: String? = nil,
        now: Date = Date()
    ) throws -> BuildRunDetail {
        let payload = try JSONDecoder().decode(GHAJobsResponse.self, from: data)
        var actionDetails: [BuildActionDetail] = []
        var stepIssues: [BuildIssueDiagnostic] = []

        for job in payload.jobs {
            let jobState = mapWorkflowState(status: job.status, conclusion: job.conclusion)
            let steps: [BuildStepDetail] = (job.steps ?? []).enumerated().map { idx, step in
                let stepState = mapWorkflowState(status: step.status, conclusion: step.conclusion)
                let num = step.number ?? (idx + 1)
                if stepState == .failed {
                    stepIssues.append(
                        BuildIssueDiagnostic(
                            id: "gha-step-\(job.id)-\(num)",
                            actionName: job.name,
                            issueType: .error,
                            message: "Step '\(step.name)' failed"
                        )
                    )
                }
                return BuildStepDetail(
                    id: "gha-step-\(job.id)-\(num)",
                    number: num,
                    name: step.name,
                    state: stepState,
                    startedAt: GitHubChecksProvider.parseISO8601(step.started_at),
                    finishedAt: GitHubChecksProvider.parseISO8601(step.completed_at)
                )
            }

            let failedStepsCount = steps.filter { $0.state == .failed }.count
            actionDetails.append(
                BuildActionDetail(
                    id: "gha-job-\(job.id)",
                    name: job.name,
                    actionType: "JOB",
                    state: jobState,
                    startedAt: GitHubChecksProvider.parseISO8601(job.started_at),
                    finishedAt: GitHubChecksProvider.parseISO8601(job.completed_at),
                    errorCount: max(failedStepsCount, jobState == .failed ? 1 : 0),
                    webURL: job.html_url.flatMap(URL.init(string:)),
                    steps: steps
                )
            )
        }

        let defaultAction = actionDetails.first(where: { $0.state == .failed })?.name ?? run.workflowName
        let parsedLog = extractLogErrors(from: failedLogText, defaultActionName: defaultAction)
        let combinedIssues = ASCClient.compactIssues(parsedLog.issues + stepIssues)

        return BuildRunDetail(
            runID: run.id,
            fetchedAt: now,
            source: .githubActions,
            actions: actionDetails,
            issues: combinedIssues,
            rawSummary: parsedLog.summary
        )
    }

    /// Fetches failed jobs, failed steps, and compact failed log error lines for a GitHub Actions run.
    public func fetchFailureDiagnostics(
        for run: CloudBuildRun,
        now: Date = Date()
    ) async throws -> BuildFailureDiagnostics {
        guard let ghPath = GitHubChecksProvider.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        guard run.id.hasPrefix(Self.runIDPrefix) else {
            return BuildFailureDiagnostics(
                runID: run.id,
                projectName: run.projectName,
                workflowName: run.workflowName,
                buildNumber: run.buildNumber,
                branch: run.branch,
                commitSHA: run.commitSHA,
                webURL: run.webURL,
                fetchedAt: now,
                source: .githubActions,
                rawSummary: run.failureSummary
            )
        }

        let numericID = String(run.id.dropFirst(Self.runIDPrefix.count))
        let repo = Self.repoFullName(fromProjectID: run.projectID)
        let jobsPath = "repos/\(repo)/actions/runs/\(numericID)/jobs?per_page=30"

        async let jobsData = try? processRunner.runProcess(executable: ghPath, arguments: ["api", jobsPath])
        async let logData = try? processRunner.runProcess(
            executable: ghPath,
            arguments: ["run", "view", numericID, "--repo", repo, "--log-failed"]
        )

        let rawJobs = await jobsData
        let rawLogText = (await logData).flatMap { String(data: $0, encoding: .utf8) }

        if let rawJobs,
           let decoded = try? Self.decodeJobsDiagnostics(
            from: rawJobs,
            run: run,
            failedLogText: rawLogText,
            now: now
           ) {
            return decoded
        }

        let parsedLog = Self.extractLogErrors(from: rawLogText, defaultActionName: run.workflowName)
        return BuildFailureDiagnostics(
            runID: run.id,
            projectName: run.projectName,
            workflowName: run.workflowName,
            buildNumber: run.buildNumber,
            branch: run.branch,
            commitSHA: run.commitSHA,
            webURL: run.webURL,
            fetchedAt: now,
            source: .githubActions,
            issues: parsedLog.issues,
            rawSummary: parsedLog.summary ?? run.failureSummary
        )
    }

    public static func decodeJobsDiagnostics(
        from data: Data,
        run: CloudBuildRun,
        failedLogText: String? = nil,
        now: Date = Date()
    ) throws -> BuildFailureDiagnostics {
        let payload = try JSONDecoder().decode(GHAJobsResponse.self, from: data)
        var actions: [BuildActionDiagnostic] = []
        var stepIssues: [BuildIssueDiagnostic] = []

        for job in payload.jobs {
            let conclusion = (job.conclusion ?? job.status ?? "unknown").uppercased()
            let failedSteps = (job.steps ?? []).filter { step in
                let c = (step.conclusion ?? "").lowercased()
                return c == "failure" || c == "timed_out" || c == "action_required"
            }
            let jobFailed = conclusion == "FAILURE" || conclusion == "TIMED_OUT" || conclusion == "ACTION_REQUIRED"
            let errorCount = max(failedSteps.count, jobFailed ? 1 : 0)

            actions.append(
                BuildActionDiagnostic(
                    id: "gha-job-\(job.id)",
                    name: job.name,
                    actionType: "JOB",
                    completionStatus: jobFailed ? "FAILED" : conclusion,
                    errorCount: errorCount
                )
            )

            for step in failedSteps {
                stepIssues.append(
                    BuildIssueDiagnostic(
                        id: "gha-step-\(job.id)-\(step.number ?? 0)",
                        actionName: job.name,
                        issueType: .error,
                        message: "Step '\(step.name)' failed"
                    )
                )
            }
        }

        let defaultAction = actions.first(where: \.didFail)?.name ?? run.workflowName
        let parsedLog = extractLogErrors(from: failedLogText, defaultActionName: defaultAction)
        let combinedIssues = ASCClient.compactIssues(parsedLog.issues + stepIssues)

        return BuildFailureDiagnostics(
            runID: run.id,
            projectName: run.projectName,
            workflowName: run.workflowName,
            buildNumber: run.buildNumber,
            branch: run.branch,
            commitSHA: run.commitSHA,
            webURL: run.webURL,
            fetchedAt: now,
            source: .githubActions,
            actions: actions,
            issues: combinedIssues,
            rawSummary: parsedLog.summary
        )
    }

    static func extractLogErrors(
        from rawLog: String?,
        defaultActionName: String
    ) -> (issues: [BuildIssueDiagnostic], summary: String?) {
        guard let rawLog, !rawLog.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ([], nil)
        }

        let cleanedLines = rawLog
            .components(separatedBy: .newlines)
            .map(cleanLogLine)
            .filter { !$0.isEmpty }

        var extractedIssues: [BuildIssueDiagnostic] = []
        var signalLines: [String] = []

        for (idx, line) in cleanedLines.enumerated() {
            if let range = line.range(of: "##[error]") {
                let msg = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !msg.isEmpty {
                    let prefixJob = extractJobPrefix(from: line) ?? defaultActionName
                    extractedIssues.append(
                        BuildIssueDiagnostic(
                            id: "gha-log-\(idx)",
                            actionName: prefixJob,
                            issueType: .error,
                            message: msg
                        )
                    )
                }
                signalLines.append(line)
            } else if isHighSignalErrorLine(line) {
                signalLines.append(line)
            }
        }

        let tailLines = signalLines.isEmpty
            ? Array(cleanedLines.suffix(18))
            : Array(signalLines.suffix(20))
        let joined = tailLines.joined(separator: "\n")
        let capped = joined.count > 1_800 ? String(joined.suffix(1_800)) : joined
        return (extractedIssues, capped.isEmpty ? nil : capped)
    }

    private static func cleanLogLine(_ line: String) -> String {
        let noANSI = line.replacingOccurrences(
            of: "\u{001B}\\[[0-9;]*[A-Za-z]",
            with: "",
            options: .regularExpression
        )
        let noTimestamp = noANSI.replacingOccurrences(
            of: #"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z\s*"#,
            with: "",
            options: .regularExpression
        )
        return noTimestamp.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func extractJobPrefix(from line: String) -> String? {
        let tabs = line.split(separator: "\t", maxSplits: 2)
        guard tabs.count >= 2 else { return nil }
        let candidate = tabs[0].trimmingCharacters(in: .whitespacesAndNewlines)
        return candidate.isEmpty ? nil : candidate
    }

    private static func isHighSignalErrorLine(_ line: String) -> Bool {
        let lower = line.lowercased()
        return lower.contains("error:") || lower.contains("error ")
            || lower.contains("fatal:") || lower.contains("failed")
            || lower.contains("exit code") || lower.contains("not found")
    }
}

private struct GHAJobsResponse: Decodable {
    let jobs: [GHAJob]

    struct GHAJob: Decodable {
        let id: Int
        let name: String
        let status: String?
        let conclusion: String?
        let started_at: String?
        let completed_at: String?
        let html_url: String?
        let steps: [GHAStep]?

        struct GHAStep: Decodable {
            let name: String
            let status: String?
            let conclusion: String?
            let number: Int?
            let started_at: String?
            let completed_at: String?
        }
    }
}
