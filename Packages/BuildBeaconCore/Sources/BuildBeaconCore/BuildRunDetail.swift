import Foundation

/// Single step inside a GitHub Actions job (for example, Checkout, Build, Deploy).
public struct BuildStepDetail: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let number: Int
    public let name: String
    public let state: BuildState
    public let startedAt: Date?
    public let finishedAt: Date?

    public init(
        id: String,
        number: Int,
        name: String,
        state: BuildState,
        startedAt: Date? = nil,
        finishedAt: Date? = nil
    ) {
        self.id = id
        self.number = number
        self.name = name
        self.state = state
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }

    public func duration(now: Date = Date()) -> TimeInterval? {
        guard let startedAt else { return nil }
        guard let end = state.isActive ? now : finishedAt else { return nil }
        let delta = end.timeIntervalSince(startedAt)
        return delta >= 0 ? delta : nil
    }

    public func formattedDuration(now: Date = Date()) -> String {
        guard let seconds = duration(now: now) else { return "—" }
        return Self.format(seconds: seconds)
    }

    static func format(seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        let mins = total / 60
        let secs = total % 60
        if mins >= 60 {
            return "\(mins / 60)h \(mins % 60)m"
        }
        if mins > 0 {
            return "\(mins)m \(String(format: "%02d", secs))s"
        }
        return "\(secs)s"
    }
}

/// Live or completed action/job breakdown inside a build run (Xcode Cloud action or GitHub Actions job).
public struct BuildActionDetail: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let actionType: String
    public let state: BuildState
    public let startedAt: Date?
    public let finishedAt: Date?
    public let errorCount: Int
    public let warningCount: Int
    public let testFailureCount: Int
    public let analyzerWarningCount: Int
    public let webURL: URL?
    public let steps: [BuildStepDetail]

    public init(
        id: String,
        name: String,
        actionType: String,
        state: BuildState,
        startedAt: Date? = nil,
        finishedAt: Date? = nil,
        errorCount: Int = 0,
        warningCount: Int = 0,
        testFailureCount: Int = 0,
        analyzerWarningCount: Int = 0,
        webURL: URL? = nil,
        steps: [BuildStepDetail] = []
    ) {
        self.id = id
        self.name = name
        self.actionType = actionType
        self.state = state
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.errorCount = errorCount
        self.warningCount = warningCount
        self.testFailureCount = testFailureCount
        self.analyzerWarningCount = analyzerWarningCount
        self.webURL = webURL
        self.steps = steps
    }

    public var hasIssues: Bool {
        errorCount > 0 || warningCount > 0 || testFailureCount > 0 || analyzerWarningCount > 0
    }

    public func duration(now: Date = Date()) -> TimeInterval? {
        guard let startedAt else { return nil }
        guard let end = state.isActive ? now : finishedAt else { return nil }
        let delta = end.timeIntervalSince(startedAt)
        return delta >= 0 ? delta : nil
    }

    public func formattedDuration(now: Date = Date()) -> String {
        guard let seconds = duration(now: now) else { return "—" }
        return BuildStepDetail.format(seconds: seconds)
    }
}

/// On-demand detailed inspection payload for any build run (running, queued, succeeded, failed, or canceled).
public struct BuildRunDetail: Codable, Equatable, Hashable, Sendable {
    public let runID: String
    public let fetchedAt: Date
    public let source: BuildDataSource
    public let actions: [BuildActionDetail]
    public let issues: [BuildIssueDiagnostic]
    public let testFailures: [BuildTestFailureDiagnostic]
    public let rawSummary: String?

    public init(
        runID: String,
        fetchedAt: Date = Date(),
        source: BuildDataSource,
        actions: [BuildActionDetail] = [],
        issues: [BuildIssueDiagnostic] = [],
        testFailures: [BuildTestFailureDiagnostic] = [],
        rawSummary: String? = nil
    ) {
        self.runID = runID
        self.fetchedAt = fetchedAt
        self.source = source
        self.actions = actions
        self.issues = issues
        self.testFailures = testFailures
        self.rawSummary = rawSummary
    }

    public func diagnosticStatus(for state: BuildState) -> String {
        switch state {
        case .queued, .running: return "In progress"
        case .failed: return "Failed"
        case .canceled: return "Canceled"
        case .succeeded: return "Clean"
        }
    }

    public var errorIssues: [BuildIssueDiagnostic] {
        issues.filter(\.issueType.isFatal)
    }

    public var warningIssues: [BuildIssueDiagnostic] {
        issues.filter { !$0.issueType.isFatal }
    }

    public var totalErrorCount: Int {
        max(errorIssues.count, actions.reduce(0) { $0 + $1.errorCount })
    }

    public var totalWarningCount: Int {
        max(warningIssues.count, actions.reduce(0) { $0 + $1.warningCount + $1.analyzerWarningCount })
    }

    public var totalTestFailureCount: Int {
        max(testFailures.count, actions.reduce(0) { $0 + $1.testFailureCount })
    }

    /// Builds a compact clipboard report suitable for sharing or pasting directly to a coding agent.
    public func formattedSummary(for run: CloudBuildRun, now: Date = Date()) -> String {
        var lines: [String] = []
        let num = run.buildNumber.map { " #\($0)" } ?? ""
        let ref = [run.branch, run.shortSHA].compactMap { $0 }.joined(separator: " @ ")
        lines.append("BuildBeacon · Build Detail")
        lines.append("Build: \(run.projectName) · \(run.workflowName)\(num) [\(run.state.label)]")
        if !ref.isEmpty { lines.append("Ref: \(ref)") }
        if let msg = run.commitMessage, !msg.isEmpty { lines.append("Commit: \(msg)") }
        lines.append("Source: \(source.displayName) · Duration: \(run.formattedDuration(now: now))")

        if !actions.isEmpty {
            lines.append("")
            lines.append(source == .githubActions ? "Jobs (\(actions.count)):" : "Actions (\(actions.count)):")
            for action in actions {
                lines.append("  - [\(action.state.label.uppercased())] \(action.name) (\(action.formattedDuration(now: now)))")
                for step in action.steps {
                    lines.append("      \(step.number). [\(step.state.label.uppercased())] \(step.name) (\(step.formattedDuration(now: now)))")
                }
            }
        }

        if !errorIssues.isEmpty {
            lines.append("")
            lines.append("Errors (\(errorIssues.count)):")
            for (idx, issue) in errorIssues.enumerated() {
                let loc = issue.locationLabel.map { "\($0) — " } ?? ""
                lines.append("  \(idx + 1). [\(issue.actionName)] \(loc)\(issue.message)")
            }
        }

        if !testFailures.isEmpty {
            lines.append("")
            lines.append("Test Failures (\(testFailures.count)):")
            for (idx, failure) in testFailures.enumerated() {
                let loc = failure.locationLabel.map { " (\($0))" } ?? ""
                let msg = failure.message.map { " — \($0)" } ?? ""
                lines.append("  \(idx + 1). [\(failure.actionName)] \(failure.qualifiedName)\(loc)\(msg)")
            }
        }

        if !warningIssues.isEmpty {
            lines.append("")
            lines.append("Warnings (\(warningIssues.count)):")
            for (idx, issue) in warningIssues.prefix(10).enumerated() {
                let loc = issue.locationLabel.map { "\($0) — " } ?? ""
                lines.append("  \(idx + 1). [\(issue.actionName)] \(loc)\(issue.message)")
            }
        }

        if let raw = rawSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            lines.append("")
            lines.append("Summary:")
            for line in raw.components(separatedBy: .newlines).prefix(20) {
                lines.append("  \(line)")
            }
        }

        if let url = run.webURL {
            lines.append("")
            lines.append("URL: \(url.absoluteString)")
        }

        return lines.joined(separator: "\n")
    }
}
