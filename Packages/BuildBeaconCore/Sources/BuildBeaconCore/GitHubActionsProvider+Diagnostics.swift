import Foundation

extension GitHubActionsProvider {
    public func fetchBuildDetail(
        for run: CloudBuildRun, now: Date = Date()
    ) async throws -> BuildRunDetail {
        try await fetchJobReport(for: run, now: now, allowLogOnly: false).detail
    }

    public func fetchFailureDiagnostics(
        for run: CloudBuildRun, now: Date = Date()
    ) async throws -> BuildFailureDiagnostics {
        try await fetchJobReport(for: run, now: now, allowLogOnly: true).diagnostics
    }

    typealias JobReport = (detail: BuildRunDetail, diagnostics: BuildFailureDiagnostics)

    private func fetchJobReport(for run: CloudBuildRun, now: Date, allowLogOnly: Bool) async throws -> JobReport {
        guard let ghPath = GitHubChecksProvider.locateGHExecutable() else {
            throw GitHubChecksError.ghNotInstalled
        }
        return try await Self.fetchJobReport(for: run, now: now, allowLogOnly: allowLogOnly) { [processRunner] args in
            try await processRunner.runProcess(executable: ghPath, arguments: args)
        }
    }

    static func fetchJobReport(
        for run: CloudBuildRun, now: Date, allowLogOnly: Bool,
        request: @escaping @Sendable ([String]) async throws -> Data
    ) async throws -> JobReport {
        guard run.id.hasPrefix(runIDPrefix) else {
            return JobEvidence(jobs: [], run: run, log: nil).report(now: now)
        }
        let numericID = String(run.id.dropFirst(runIDPrefix.count))
        let repo = repoFullName(fromProjectID: run.projectID)
        async let jobsData = request(["api", "repos/\(repo)/actions/runs/\(numericID)/jobs?per_page=30"])
        async let logData: Data? = run.state == .failed
            ? try? request(["run", "view", numericID, "--repo", repo, "--log-failed"])
            : nil

        let jobs: [GHAJobsResponse.GHAJob]
        do {
            jobs = try JSONDecoder().decode(GHAJobsResponse.self, from: await jobsData).jobs
        } catch {
            guard allowLogOnly else { throw error }
            jobs = []
        }
        let log = (await logData).flatMap { String(data: $0, encoding: .utf8) }
        let evidence = JobEvidence(jobs: jobs, run: run, log: log)
        let candidates = jobs.filter { $0.state != .succeeded }
        guard run.state == .failed,
              evidence.logIssues.isEmpty || candidates.contains(where: { $0.steps?.isEmpty != false }) else {
            return evidence.report(now: now)
        }

        // Jobs can fail before acquiring a runner. Annotations may be the only output.
        let annotations = await withTaskGroup(of: [BuildIssueDiagnostic].self) { group in
            for job in candidates.prefix(4) {
                group.addTask {
                    let path = "repos/\(repo)/check-runs/\(job.id)/annotations?per_page=20"
                    do {
                        let data = try await request(["api", path])
                        return try decodeAnnotations(data, job: job)
                    } catch {
                        // A missing check run or insufficient Checks access must not hide logs.
                        return []
                    }
                }
            }
            var issues: [BuildIssueDiagnostic] = []
            for await batch in group { issues += batch }
            return issues
        }
        try Task.checkCancellation()
        return evidence.report(now: now, annotations: annotations)
    }

    private static func decodeAnnotations(_ data: Data, job: GHAJobsResponse.GHAJob) throws -> [BuildIssueDiagnostic] {
        struct Annotation: Decodable {
            let annotation_level: String
            let message: String
            let path: String?
            let start_line: Int?
        }
        let annotations = try JSONDecoder().decode([Annotation].self, from: data)
        return annotations.enumerated().compactMap { index, item in
            let type: BuildIssueType
            switch item.annotation_level.lowercased() {
            case "failure": type = .error
            case "warning": type = .warning
            default: return nil
            }
            let message = item.message.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !message.isEmpty, !isExitNotice(message) else { return nil }
            let path = item.path == ".github" ? nil : item.path
            return BuildIssueDiagnostic(
                id: "gha-annotation-\(job.id)-\(index)", actionName: job.name, issueType: type,
                message: message, filePath: path, lineNumber: path == nil ? nil : item.start_line
            )
        }
    }

    public static func decodeJobsDetail(
        from data: Data, run: CloudBuildRun, failedLogText: String? = nil, now: Date = Date()
    ) throws -> BuildRunDetail {
        let payload = try JSONDecoder().decode(GHAJobsResponse.self, from: data)
        return JobEvidence(jobs: payload.jobs, run: run, log: failedLogText).report(now: now).detail
    }

    public static func decodeJobsDiagnostics(
        from data: Data, run: CloudBuildRun, failedLogText: String? = nil, now: Date = Date()
    ) throws -> BuildFailureDiagnostics {
        let payload = try JSONDecoder().decode(GHAJobsResponse.self, from: data)
        return JobEvidence(jobs: payload.jobs, run: run, log: failedLogText).report(now: now).diagnostics
    }

    /// Keep the timeline and cached report consistent, including failures with no steps.
    private struct JobEvidence {
        let run: CloudBuildRun
        let jobs: [GHAJobsResponse.GHAJob]
        let logIssues: [BuildIssueDiagnostic]
        let summary: String?
        let inferFailure: Bool

        init(jobs: [GHAJobsResponse.GHAJob], run: CloudBuildRun, log: String?) {
            self.jobs = jobs
            self.run = run
            let failed = jobs.first { $0.state == .failed }
            inferFailure = run.state == .failed && failed == nil
            let name = failed?.name ?? jobs.first { $0.state != .succeeded }?.name ?? run.workflowName
            let parsed = extractLogErrors(from: log, defaultActionName: name)
            logIssues = parsed.issues
            summary = parsed.summary ?? (jobs.isEmpty ? run.failureSummary : nil)
        }

        func report(now: Date, annotations: [BuildIssueDiagnostic] = []) -> JobReport {
            var actions: [BuildActionDiagnostic] = []
            var details: [BuildActionDetail] = []
            var issues = logIssues + annotations
            let explained = Set(issues.filter(\.issueType.isFatal).map(\.actionName))
            for job in jobs {
                let state: BuildState = inferFailure && job.state != .succeeded ? .failed : job.state
                let steps = job.stepDetails
                let failures = steps.filter { $0.state == .failed }
                let errorCount = max(failures.count, state == .failed ? 1 : 0)
                let id = "gha-job-\(job.id)"
                let conclusion = (job.conclusion ?? job.status ?? "unknown").uppercased()
                actions.append(BuildActionDiagnostic(
                    id: id, name: job.name, actionType: "JOB",
                    completionStatus: state == .failed ? "FAILED" : conclusion, errorCount: errorCount
                ))
                details.append(BuildActionDetail(
                    id: id, name: job.name, actionType: "JOB", state: state,
                    startedAt: GitHubChecksProvider.parseISO8601(job.started_at),
                    finishedAt: GitHubChecksProvider.parseISO8601(job.completed_at),
                    errorCount: errorCount, webURL: job.html_url.flatMap(URL.init(string:)), steps: steps
                ))
                if !explained.contains(job.name) {
                    for step in failures {
                        issues.append(BuildIssueDiagnostic(
                            id: step.id, actionName: job.name, issueType: .error, message: "Step '\(step.name)' failed"
                        ))
                    }
                }
            }
            // Alphabetical job ordering must not promote a synthetic step over an actual cause.
            func isSpecificError(_ issue: BuildIssueDiagnostic) -> Bool {
                issue.issueType.isFatal && explained.contains(issue.actionName)
            }
            let combined = ASCClient.compactIssues(issues).sorted { isSpecificError($0) && !isSpecificError($1) }
            let detail = BuildRunDetail(
                runID: run.id, fetchedAt: now, source: .githubActions,
                actions: details, issues: combined, rawSummary: summary
            )
            let diagnostics = BuildFailureDiagnostics(
                runID: run.id, projectName: run.projectName, workflowName: run.workflowName,
                buildNumber: run.buildNumber, branch: run.branch, commitSHA: run.commitSHA,
                webURL: run.webURL, fetchedAt: now, source: .githubActions,
                actions: actions, issues: combined, rawSummary: summary
            )
            return (detail, diagnostics)
        }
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

        var errors: [BuildIssueDiagnostic] = []
        var signals: [BuildIssueDiagnostic] = []
        var signalLines: [String] = []

        for (idx, line) in cleanedLines.enumerated() {
            let marker = line.range(of: "##[error]")
            let content = marker.map { line[$0.upperBound...] } ?? line.split(separator: "\t", maxSplits: 2).last ?? line[...]
            let message = content.trimmingCharacters(in: .whitespaces)
            guard !message.isEmpty, marker != nil || isHighSignalErrorLine(message), !isExitNotice(message) else { continue }
            let issue = BuildIssueDiagnostic(
                id: "gha-log-\(idx)", actionName: extractJobPrefix(from: line) ?? defaultActionName,
                issueType: .error, message: message
            )
            if marker != nil {
                errors.append(issue)
            } else {
                signals.append(issue)
            }
            signalLines.append(line)
        }

        let explicit = Set(errors.map(\.actionName))
        errors += signals.filter { !explicit.contains($0.actionName) }
        let tailLines = signalLines.isEmpty ? cleanedLines.suffix(18) : signalLines.suffix(20)
        let joined = tailLines.joined(separator: "\n")
        let capped = String(joined.suffix(1_800))
        return (errors, capped.isEmpty ? nil : capped)
    }

    private static func isExitNotice(_ message: String) -> Bool {
        message.range(of: #"^Process completed with exit code -?\d+\.?$"#, options: [.regularExpression, .caseInsensitive]) != nil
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
        return lower.contains("error:") || lower.hasPrefix("error ") || lower.contains("fatal:")
            || lower.contains("failed:") || lower.hasPrefix("failed ")
            || (lower.contains("test case") && lower.contains(" failed"))
            || lower.contains("not found")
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

        var state: BuildState {
            GitHubActionsProvider.mapWorkflowState(
                status: status ?? (conclusion == nil ? nil : "completed"), conclusion: conclusion
            )
        }

        var stepDetails: [BuildStepDetail] {
            (steps ?? []).enumerated().map { index, step in
                let number = step.number ?? index + 1
                return BuildStepDetail(
                    id: "gha-step-\(id)-\(number)", number: number, name: step.name,
                    state: GitHubActionsProvider.mapWorkflowState(
                        status: step.status ?? (step.conclusion == nil ? nil : "completed"), conclusion: step.conclusion
                    ),
                    startedAt: GitHubChecksProvider.parseISO8601(step.started_at),
                    finishedAt: GitHubChecksProvider.parseISO8601(step.completed_at)
                )
            }
        }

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
