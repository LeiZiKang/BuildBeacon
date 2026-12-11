import Foundation

/// Severity category for an Xcode Cloud build issue.
public enum BuildIssueType: String, Codable, Hashable, Sendable {
    case error
    case testFailure
    case warning
    case analyzerWarning

    public var label: String {
        switch self {
        case .error: return "Error"
        case .testFailure: return "Test Failure"
        case .warning: return "Warning"
        case .analyzerWarning: return "Analyzer Warning"
        }
    }

    public var sortPriority: Int {
        switch self {
        case .error: return 0
        case .testFailure: return 1
        case .warning: return 2
        case .analyzerWarning: return 3
        }
    }

    public var isFatal: Bool {
        self == .error || self == .testFailure
    }

    public static func fromASC(_ raw: String?) -> BuildIssueType {
        switch raw?.uppercased() {
        case "ERROR": return .error
        case "TEST_FAILURE": return .testFailure
        case "ANALYZER_WARNING": return .analyzerWarning
        default: return .warning
        }
    }
}

/// Summary of a single Xcode Cloud build action (Build, Archive, Test, Analyze).
public struct BuildActionDiagnostic: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let actionType: String
    public let completionStatus: String
    public let errorCount: Int
    public let warningCount: Int
    public let testFailureCount: Int
    public let analyzerWarningCount: Int

    public init(
        id: String,
        name: String,
        actionType: String,
        completionStatus: String,
        errorCount: Int = 0,
        warningCount: Int = 0,
        testFailureCount: Int = 0,
        analyzerWarningCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.actionType = actionType
        self.completionStatus = completionStatus
        self.errorCount = errorCount
        self.warningCount = warningCount
        self.testFailureCount = testFailureCount
        self.analyzerWarningCount = analyzerWarningCount
    }

    public var didFail: Bool {
        let status = completionStatus.uppercased()
        return status == "FAILED" || status == "ERRORED" || errorCount > 0 || testFailureCount > 0
    }
}

/// Single compiler, archive, or build-system diagnostic emitted by Xcode Cloud.
public struct BuildIssueDiagnostic: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let actionName: String
    public let issueType: BuildIssueType
    public let message: String
    public let filePath: String?
    public let lineNumber: Int?
    public let category: String?

    public init(
        id: String,
        actionName: String,
        issueType: BuildIssueType,
        message: String,
        filePath: String? = nil,
        lineNumber: Int? = nil,
        category: String? = nil
    ) {
        self.id = id
        self.actionName = actionName
        self.issueType = issueType
        self.message = message
        self.filePath = filePath
        self.lineNumber = lineNumber
        self.category = category
    }

    /// Compact `file:line` location label for CLI output and UI rows.
    public var locationLabel: String? {
        guard let filePath, !filePath.isEmpty else { return nil }
        if let lineNumber, lineNumber > 0 {
            return "\(filePath):\(lineNumber)"
        }
        return filePath
    }

    /// Basename + line number for tight single-line summaries.
    public var shortLocationLabel: String? {
        guard let filePath, !filePath.isEmpty else { return nil }
        let file = (filePath as NSString).lastPathComponent
        if let lineNumber, lineNumber > 0 {
            return "\(file):\(lineNumber)"
        }
        return file
    }
}

/// Single failed unit or UI test captured from an Xcode Cloud test action.
public struct BuildTestFailureDiagnostic: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let actionName: String
    public let className: String?
    public let testName: String
    public let message: String?
    public let filePath: String?
    public let lineNumber: Int?

    public init(
        id: String,
        actionName: String,
        className: String? = nil,
        testName: String,
        message: String? = nil,
        filePath: String? = nil,
        lineNumber: Int? = nil
    ) {
        self.id = id
        self.actionName = actionName
        self.className = className
        self.testName = testName
        self.message = message
        self.filePath = filePath
        self.lineNumber = lineNumber
    }

    public var qualifiedName: String {
        if let className, !className.isEmpty {
            return "\(className).\(testName)"
        }
        return testName
    }

    public var locationLabel: String? {
        guard let filePath, !filePath.isEmpty else { return nil }
        if let lineNumber, lineNumber > 0 {
            return "\(filePath):\(lineNumber)"
        }
        return filePath
    }
}

/// Compact, token-efficient failure report cached locally by BuildBeacon.app for CLI and UI inspection.
public struct BuildFailureDiagnostics: Codable, Equatable, Hashable, Sendable {
    public let runID: String
    public let projectName: String
    public let workflowName: String
    public let buildNumber: Int?
    public let branch: String?
    public let commitSHA: String?
    public let webURL: URL?
    public let fetchedAt: Date
    public let source: BuildDataSource
    public let actions: [BuildActionDiagnostic]
    public let issues: [BuildIssueDiagnostic]
    public let testFailures: [BuildTestFailureDiagnostic]
    public let rawSummary: String?

    public init(
        runID: String,
        projectName: String,
        workflowName: String,
        buildNumber: Int? = nil,
        branch: String? = nil,
        commitSHA: String? = nil,
        webURL: URL? = nil,
        fetchedAt: Date = Date(),
        source: BuildDataSource,
        actions: [BuildActionDiagnostic] = [],
        issues: [BuildIssueDiagnostic] = [],
        testFailures: [BuildTestFailureDiagnostic] = [],
        rawSummary: String? = nil
    ) {
        self.runID = runID
        self.projectName = projectName
        self.workflowName = workflowName
        self.buildNumber = buildNumber
        self.branch = branch
        self.commitSHA = commitSHA
        self.webURL = webURL
        self.fetchedAt = fetchedAt
        self.source = source
        self.actions = actions
        self.issues = issues
        self.testFailures = testFailures
        self.rawSummary = rawSummary
    }

    public var errorIssues: [BuildIssueDiagnostic] {
        issues.filter(\.issueType.isFatal)
    }

    public var warningIssues: [BuildIssueDiagnostic] {
        issues.filter { !$0.issueType.isFatal }
    }

    public var failedActions: [BuildActionDiagnostic] {
        actions.filter(\.didFail)
    }

    public var hasDetails: Bool {
        !issues.isEmpty || !testFailures.isEmpty || !failedActions.isEmpty || !(rawSummary ?? "").isEmpty
    }

    /// Single-line failure headline embedded in `state.json`, `buildbeacon status`, and macOS rows.
    public var oneLineSummary: String? {
        if let first = errorIssues.first {
            let prefix = first.shortLocationLabel.map { "\($0) — " } ?? ""
            let extra = errorIssues.count - 1
            let suffix = extra > 0 ? " (+\(extra) more)" : ""
            return Self.clamp("\(prefix)\(first.message)\(suffix)", maxLength: 140)
        }
        if let firstTest = testFailures.first {
            let detail = firstTest.message.map { " — \($0)" } ?? ""
            let extra = testFailures.count - 1
            let suffix = extra > 0 ? " (+\(extra) more)" : ""
            return Self.clamp("\(firstTest.qualifiedName)\(detail)\(suffix)", maxLength: 140)
        }
        if let raw = rawSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            let firstLine = raw.components(separatedBy: .newlines).first ?? raw
            return Self.clamp(firstLine, maxLength: 140)
        }
        if let action = failedActions.first {
            let suffix = failedActions.count > 1 ? " (+\(failedActions.count - 1) actions)" : ""
            return "\(action.name) failed\(suffix)"
        }
        return nil
    }

    /// Concise plain-text report optimized for coding agents to read directly without opening a browser.
    public var formattedReport: String {
        var lines: [String] = []
        let num = buildNumber.map { " #\($0)" } ?? ""
        let refParts = [branch, commitSHA.map { String($0.prefix(7)) }].compactMap { $0 }
        let refSuffix = refParts.isEmpty ? "" : " (\(refParts.joined(separator: " @ ")))"

        lines.append("BuildBeacon · Failure Diagnostics")
        lines.append("Build: \(projectName) · \(workflowName)\(num)\(refSuffix)")
        lines.append("Run ID: \(runID) · Source: \(source.displayName)")

        if !failedActions.isEmpty {
            let actionSummaries = failedActions.map { action -> String in
                var counts: [String] = []
                if action.errorCount > 0 { counts.append("\(action.errorCount) error\(action.errorCount == 1 ? "" : "s")") }
                if action.testFailureCount > 0 { counts.append("\(action.testFailureCount) test failure\(action.testFailureCount == 1 ? "" : "s")") }
                let detail = counts.isEmpty ? action.completionStatus.lowercased() : counts.joined(separator: ", ")
                return "\(action.name) (\(detail))"
            }
            lines.append("Failed Actions: \(actionSummaries.joined(separator: "; "))")
        }

        if !errorIssues.isEmpty {
            lines.append("")
            lines.append("Errors (\(errorIssues.count)):")
            for (index, issue) in errorIssues.enumerated() {
                let loc = issue.locationLabel.map { "\($0) — " } ?? ""
                lines.append("  \(index + 1). [\(issue.actionName)] \(loc)\(issue.message)")
            }
        }

        if !testFailures.isEmpty {
            lines.append("")
            lines.append("Test Failures (\(testFailures.count)):")
            for (index, failure) in testFailures.enumerated() {
                let loc = failure.locationLabel.map { " (\($0))" } ?? ""
                let msg = failure.message.map { " — \($0)" } ?? ""
                lines.append("  \(index + 1). [\(failure.actionName)] \(failure.qualifiedName)\(loc)\(msg)")
            }
        }

        if let raw = rawSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            lines.append("")
            lines.append("Summary:")
            for line in raw.components(separatedBy: .newlines).prefix(20) {
                lines.append("  \(line)")
            }
        }

        if errorIssues.isEmpty && testFailures.isEmpty && (rawSummary ?? "").isEmpty {
            lines.append("")
            lines.append("No structured compiler or test issues were returned by \(source.displayName).")
        }

        if let webURL {
            lines.append("")
            lines.append("URL: \(webURL.absoluteString)")
        }

        return lines.joined(separator: "\n")
    }

    private static func clamp(_ text: String, maxLength: Int) -> String {
        let cleaned = text.replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > maxLength else { return cleaned }
        return String(cleaned.prefix(maxLength - 1)) + "…"
    }
}
