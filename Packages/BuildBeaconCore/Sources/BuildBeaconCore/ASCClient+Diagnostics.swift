import Foundation

extension ASCClient {
    /// Maximum structured issues and test failures retained per build so local snapshots stay compact.
    private static let maxFatalIssues = 30
    private static let maxWarningIssues = 10
    private static let maxTestFailures = 30

    /// Fetches live or completed action progress, issues (errors + warnings), and test failures for any build run.
    public func fetchBuildDetail(
        credentials: ASCCredentials,
        for run: CloudBuildRun,
        now: Date = Date()
    ) async throws -> BuildRunDetail {
        let token = try ASCJWTGenerator.makeToken(credentials: credentials, now: now)
        let actionsURL = baseURL
            .appending(path: "ciBuildRuns/\(run.id)/actions")
            .appending(queryItems: [URLQueryItem(name: "limit", value: "50")])
        let actionsData = try await get(url: actionsURL, token: token)
        let actionDetails = try Self.decodeBuildActionDetails(from: actionsData)

        let inspectable = actionDetails.filter { action in
            action.state == .failed || action.hasIssues || (run.state == .failed && !action.state.isActive)
        }

        let collected = await withTaskGroup(
            of: (issues: [BuildIssueDiagnostic], tests: [BuildTestFailureDiagnostic]).self
        ) { group in
            for action in inspectable {
                group.addTask { [self] in
                    let issues = await self.fetchActionIssues(actionID: action.id, actionName: action.name, token: token)
                    let shouldFetchTests = action.actionType.uppercased() == "TEST"
                        && (action.state == .failed || action.testFailureCount > 0)
                    let tests = shouldFetchTests
                        ? await self.fetchActionTestFailures(actionID: action.id, actionName: action.name, token: token)
                        : []
                    return (issues, tests)
                }
            }
            var allIssues: [BuildIssueDiagnostic] = []
            var allTests: [BuildTestFailureDiagnostic] = []
            for await item in group {
                allIssues.append(contentsOf: item.issues)
                allTests.append(contentsOf: item.tests)
            }
            return (allIssues, allTests)
        }

        return BuildRunDetail(
            runID: run.id,
            fetchedAt: now,
            source: .appStoreConnect,
            actions: actionDetails,
            issues: Self.compactIssues(collected.0),
            testFailures: Self.compactTestFailures(collected.1)
        )
    }

    /// Fetches failed actions, compiler/build issues, and failed test results for an Xcode Cloud build run.
    public func fetchFailureDiagnostics(
        credentials: ASCCredentials,
        for run: CloudBuildRun,
        now: Date = Date()
    ) async throws -> BuildFailureDiagnostics {
        let token = try ASCJWTGenerator.makeToken(credentials: credentials, now: now)
        let actionsURL = baseURL
            .appending(path: "ciBuildRuns/\(run.id)/actions")
            .appending(queryItems: [URLQueryItem(name: "limit", value: "50")])
        let actionsData = try await get(url: actionsURL, token: token)
        let actions = try Self.decodeBuildActions(from: actionsData)

        let targetActions = actions.filter { $0.didFail }
        let inspectedActions = targetActions.isEmpty ? actions : targetActions

        let actionDetails = await withTaskGroup(
            of: (issues: [BuildIssueDiagnostic], tests: [BuildTestFailureDiagnostic]).self
        ) { group in
            for action in inspectedActions {
                group.addTask { [self] in
                    let issues = await self.fetchActionIssues(action: action, token: token)
                    let shouldFetchTests = action.actionType.uppercased() == "TEST" || action.testFailureCount > 0
                    let tests = shouldFetchTests
                        ? await self.fetchActionTestFailures(action: action, token: token)
                        : []
                    return (issues, tests)
                }
            }
            var allIssues: [BuildIssueDiagnostic] = []
            var allTests: [BuildTestFailureDiagnostic] = []
            for await item in group {
                allIssues.append(contentsOf: item.issues)
                allTests.append(contentsOf: item.tests)
            }
            return (allIssues, allTests)
        }

        let normalizedIssues = Self.compactIssues(actionDetails.0)
        let normalizedTests = Self.compactTestFailures(actionDetails.1)

        return BuildFailureDiagnostics(
            runID: run.id,
            projectName: run.projectName,
            workflowName: run.workflowName,
            buildNumber: run.buildNumber,
            branch: run.branch,
            commitSHA: run.commitSHA,
            webURL: run.webURL,
            fetchedAt: now,
            source: .appStoreConnect,
            actions: actions,
            issues: normalizedIssues,
            testFailures: normalizedTests
        )
    }

    private func fetchActionIssues(action: BuildActionDiagnostic, token: String) async -> [BuildIssueDiagnostic] {
        await fetchActionIssues(actionID: action.id, actionName: action.name, token: token)
    }

    private func fetchActionIssues(actionID: String, actionName: String, token: String) async -> [BuildIssueDiagnostic] {
        let url = baseURL
            .appending(path: "ciBuildActions/\(actionID)/issues")
            .appending(queryItems: [URLQueryItem(name: "limit", value: "50")])
        guard let data = try? await get(url: url, token: token),
              let decoded = try? Self.decodeIssues(from: data, actionName: actionName) else {
            return []
        }
        return decoded
    }

    private func fetchActionTestFailures(
        action: BuildActionDiagnostic,
        token: String
    ) async -> [BuildTestFailureDiagnostic] {
        await fetchActionTestFailures(actionID: action.id, actionName: action.name, token: token)
    }

    private func fetchActionTestFailures(
        actionID: String,
        actionName: String,
        token: String
    ) async -> [BuildTestFailureDiagnostic] {
        let url = baseURL
            .appending(path: "ciBuildActions/\(actionID)/testResults")
            .appending(queryItems: [URLQueryItem(name: "limit", value: "50")])
        guard let data = try? await get(url: url, token: token),
              let decoded = try? Self.decodeTestFailures(from: data, actionName: actionName) else {
            return []
        }
        return decoded
    }

    // MARK: - Testable Decoders

    public static func decodeBuildActionDetails(from data: Data) throws -> [BuildActionDetail] {
        let envelope: ASCBuildActionsResponse
        do {
            envelope = try JSONDecoder().decode(ASCBuildActionsResponse.self, from: data)
        } catch {
            throw ASCClientError.decodingFailed(error.localizedDescription)
        }

        return envelope.data.map { raw in
            let typeLabel = raw.attributes.actionType ?? "BUILD"
            let name = raw.attributes.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedName = (name?.isEmpty == false ? name! : typeLabel.capitalized)
            let state = mapState(
                progress: raw.attributes.executionProgress,
                completion: raw.attributes.completionStatus
            )
            let counts = raw.attributes.issueCounts
            return BuildActionDetail(
                id: raw.id,
                name: resolvedName,
                actionType: typeLabel,
                state: state,
                startedAt: parseISO8601(raw.attributes.startedDate),
                finishedAt: parseISO8601(raw.attributes.finishedDate),
                errorCount: counts?.errors ?? 0,
                warningCount: counts?.warnings ?? 0,
                testFailureCount: counts?.testFailures ?? 0,
                analyzerWarningCount: counts?.analyzerWarnings ?? 0
            )
        }
    }

    public static func decodeBuildActions(from data: Data) throws -> [BuildActionDiagnostic] {
        let envelope: ASCBuildActionsResponse
        do {
            envelope = try JSONDecoder().decode(ASCBuildActionsResponse.self, from: data)
        } catch {
            throw ASCClientError.decodingFailed(error.localizedDescription)
        }

        return envelope.data.map { raw in
            let typeLabel = raw.attributes.actionType ?? "BUILD"
            let name = raw.attributes.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedName = (name?.isEmpty == false ? name! : typeLabel.capitalized)
            let status = raw.attributes.completionStatus ?? raw.attributes.executionProgress ?? "UNKNOWN"
            let counts = raw.attributes.issueCounts
            return BuildActionDiagnostic(
                id: raw.id,
                name: resolvedName,
                actionType: typeLabel,
                completionStatus: status,
                errorCount: counts?.errors ?? 0,
                warningCount: counts?.warnings ?? 0,
                testFailureCount: counts?.testFailures ?? 0,
                analyzerWarningCount: counts?.analyzerWarnings ?? 0
            )
        }
    }

    public static func decodeIssues(from data: Data, actionName: String) throws -> [BuildIssueDiagnostic] {
        let envelope: ASCIssuesResponse
        do {
            envelope = try JSONDecoder().decode(ASCIssuesResponse.self, from: data)
        } catch {
            throw ASCClientError.decodingFailed(error.localizedDescription)
        }

        return envelope.data.compactMap { raw in
            let message = raw.attributes.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !message.isEmpty else { return nil }
            return BuildIssueDiagnostic(
                id: raw.id,
                actionName: actionName,
                issueType: BuildIssueType.fromASC(raw.attributes.issueType),
                message: message,
                filePath: cleanPath(raw.attributes.fileSource?.path),
                lineNumber: raw.attributes.fileSource?.lineNumber,
                category: raw.attributes.category
            )
        }
    }

    public static func decodeTestFailures(
        from data: Data,
        actionName: String
    ) throws -> [BuildTestFailureDiagnostic] {
        let envelope: ASCTestResultsResponse
        do {
            envelope = try JSONDecoder().decode(ASCTestResultsResponse.self, from: data)
        } catch {
            throw ASCClientError.decodingFailed(error.localizedDescription)
        }

        return envelope.data.compactMap { raw in
            let status = raw.attributes.status?.uppercased() ?? ""
            guard status == "FAILURE" || status == "MIXED" else { return nil }
            let name = raw.attributes.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "UnnamedTest"
            let message = raw.attributes.message?.trimmingCharacters(in: .whitespacesAndNewlines)
            return BuildTestFailureDiagnostic(
                id: raw.id,
                actionName: actionName,
                className: raw.attributes.className,
                testName: name,
                message: message?.isEmpty == true ? nil : message,
                filePath: cleanPath(raw.attributes.fileSource?.path),
                lineNumber: raw.attributes.fileSource?.lineNumber
            )
        }
    }

    static func compactIssues(_ issues: [BuildIssueDiagnostic]) -> [BuildIssueDiagnostic] {
        var seen = Set<String>()
        let unique = issues.filter { item in
            let key = "\(item.actionName)|\(item.issueType.rawValue)|\(item.filePath ?? "")|\(item.lineNumber ?? 0)|\(item.message)"
            return seen.insert(key).inserted
        }
        let sorted = unique.sorted { lhs, rhs in
            if lhs.issueType.sortPriority != rhs.issueType.sortPriority {
                return lhs.issueType.sortPriority < rhs.issueType.sortPriority
            }
            if lhs.actionName != rhs.actionName {
                return lhs.actionName < rhs.actionName
            }
            return (lhs.filePath ?? "") < (rhs.filePath ?? "")
        }
        let fatals = Array(sorted.filter(\.issueType.isFatal).prefix(maxFatalIssues))
        let warnings = Array(sorted.filter { !$0.issueType.isFatal }.prefix(maxWarningIssues))
        return fatals + warnings
    }

    static func compactTestFailures(_ failures: [BuildTestFailureDiagnostic]) -> [BuildTestFailureDiagnostic] {
        var seen = Set<String>()
        let unique = failures.filter { item in
            let key = "\(item.actionName)|\(item.qualifiedName)|\(item.message ?? "")"
            return seen.insert(key).inserted
        }
        return Array(unique.prefix(maxTestFailures))
    }

    private static func cleanPath(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

private struct ASCBuildActionsResponse: Decodable {
    let data: [Item]

    struct Item: Decodable {
        let id: String
        let attributes: Attributes

        struct Attributes: Decodable {
            let name: String?
            let actionType: String?
            let executionProgress: String?
            let completionStatus: String?
            let startedDate: String?
            let finishedDate: String?
            let issueCounts: IssueCounts?

            struct IssueCounts: Decodable {
                let analyzerWarnings: Int?
                let errors: Int?
                let testFailures: Int?
                let warnings: Int?
            }
        }
    }
}

private struct ASCFileLocation: Decodable {
    let path: String?
    let lineNumber: Int?
}

private struct ASCIssuesResponse: Decodable {
    let data: [Item]

    struct Item: Decodable {
        let id: String
        let attributes: Attributes

        struct Attributes: Decodable {
            let issueType: String?
            let message: String?
            let fileSource: ASCFileLocation?
            let category: String?
        }
    }
}

private struct ASCTestResultsResponse: Decodable {
    let data: [Item]

    struct Item: Decodable {
        let id: String
        let attributes: Attributes

        struct Attributes: Decodable {
            let className: String?
            let name: String?
            let status: String?
            let message: String?
            let fileSource: ASCFileLocation?
        }
    }
}
