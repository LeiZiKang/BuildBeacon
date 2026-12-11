import Foundation

extension SampleBuildFixtures {
    /// Demo GitHub Actions web deployment run used in Xcode Previews.
    public static func githubActionsDemoRun(now: Date = Date()) -> CloudBuildRun {
        CloudBuildRun(
            id: "gha-9041221",
            projectID: "gha:kestrel-lab/atelier-web",
            projectName: "atelier-web",
            workflowName: "Deploy GitHub Pages",
            buildNumber: 64,
            state: .running,
            branch: "main",
            commitSHA: "e73c02b1",
            commitMessage: "Publish redesigned hero case study and sitemap",
            startedAt: now.addingTimeInterval(-42),
            createdAt: now.addingTimeInterval(-48),
            webURL: URL(string: "https://github.com/kestrel-lab/atelier-web/actions/runs/9041221"),
            source: .githubActions
        )
    }

    public static func githubRepoCandidates(now: Date = Date()) -> [GitHubActionsRepoCandidate] {
        [
            GitHubActionsRepoCandidate(
                nameWithOwner: "kestrel-lab/atelier-web",
                name: "atelier-web",
                isPrivate: false,
                defaultBranch: "main",
                pushedAt: now.addingTimeInterval(-3100)
            ),
            GitHubActionsRepoCandidate(
                nameWithOwner: "kestrel-lab/kestrel-notes",
                name: "kestrel-notes",
                isPrivate: false,
                defaultBranch: "main",
                pushedAt: now.addingTimeInterval(-5400)
            ),
            GitHubActionsRepoCandidate(
                nameWithOwner: "kestrel-lab/drift-audio",
                name: "drift-audio",
                isPrivate: true,
                defaultBranch: "main",
                pushedAt: now.addingTimeInterval(-9100)
            ),
            GitHubActionsRepoCandidate(
                nameWithOwner: "kestrel-lab/docs-site",
                name: "docs-site",
                isPrivate: false,
                defaultBranch: "main",
                pushedAt: now.addingTimeInterval(-18_400)
            )
        ]
    }

    public static func failureDiagnosticsMap(
        for runs: [CloudBuildRun],
        now: Date = Date()
    ) -> [String: BuildFailureDiagnostics] {
        var map: [String: BuildFailureDiagnostics] = [:]
        for run in runs where run.state == .failed {
            map[run.id] = failureDiagnostics(for: run, now: now)
        }
        return map
    }

    public static func failureDiagnostics(
        for run: CloudBuildRun,
        now: Date = Date()
    ) -> BuildFailureDiagnostics {
        if run.id == "hist-39" {
            return BuildFailureDiagnostics(
                runID: run.id,
                projectName: run.projectName,
                workflowName: run.workflowName,
                buildNumber: run.buildNumber,
                branch: run.branch,
                commitSHA: run.commitSHA,
                webURL: run.webURL,
                fetchedAt: now,
                source: run.source,
                actions: [
                    BuildActionDiagnostic(
                        id: "act-hist39-archive",
                        name: "Archive - iOS",
                        actionType: "ARCHIVE",
                        completionStatus: "FAILED",
                        errorCount: 1,
                        warningCount: 2
                    ),
                    BuildActionDiagnostic(
                        id: "act-hist39-test",
                        name: "Test - Unit Tests",
                        actionType: "TEST",
                        completionStatus: "FAILED",
                        testFailureCount: 1
                    )
                ],
                issues: [
                    BuildIssueDiagnostic(
                        id: "iss-hist39-1",
                        actionName: "Archive - iOS",
                        issueType: .error,
                        message: "Type 'CGFloat' has no member 'clamped(to:)'",
                        filePath: "Sources/Editor/TableResizeController.swift",
                        lineNumber: 88
                    )
                ],
                testFailures: [
                    BuildTestFailureDiagnostic(
                        id: "tst-hist39-1",
                        actionName: "Test - Unit Tests",
                        className: "TableResizeTests",
                        testName: "testMinimumColumnWidth",
                        message: "XCTAssertEqual failed: (\"32.0\") is not equal to (\"48.0\")",
                        filePath: "Tests/TableResizeTests.swift",
                        lineNumber: 54
                    )
                ]
            )
        }

        return BuildFailureDiagnostics(
            runID: run.id,
            projectName: run.projectName,
            workflowName: run.workflowName,
            buildNumber: run.buildNumber,
            branch: run.branch,
            commitSHA: run.commitSHA,
            webURL: run.webURL,
            fetchedAt: now,
            source: run.source,
            actions: [
                BuildActionDiagnostic(
                    id: "act-loom-archive",
                    name: "Archive - iOS",
                    actionType: "ARCHIVE",
                    completionStatus: "FAILED",
                    errorCount: 2,
                    warningCount: 1
                ),
                BuildActionDiagnostic(
                    id: "act-loom-test",
                    name: "Test - iOS",
                    actionType: "TEST",
                    completionStatus: "FAILED",
                    testFailureCount: 1
                )
            ],
            issues: [
                BuildIssueDiagnostic(
                    id: "iss-loom-1",
                    actionName: "Archive - iOS",
                    issueType: .error,
                    message: "Cannot find 'MTLCompileOptions' in scope",
                    filePath: "Sources/Metal/LUTPipeline.swift",
                    lineNumber: 142
                ),
                BuildIssueDiagnostic(
                    id: "iss-loom-2",
                    actionName: "Archive - iOS",
                    issueType: .error,
                    message: "Value of type 'MTLDevice' has no member 'makeLibraryV2'",
                    filePath: "Sources/Metal/LUTPipeline.swift",
                    lineNumber: 158
                )
            ],
            testFailures: [
                BuildTestFailureDiagnostic(
                    id: "tst-loom-1",
                    actionName: "Test - iOS",
                    className: "LUTPipelineTests",
                    testName: "testRawToneMapping",
                    message: "XCTAssertEqual failed: (\"0.42\") is not equal to (\"0.50\")",
                    filePath: "Tests/LUTPipelineTests.swift",
                    lineNumber: 64
                )
            ]
        )
    }
}
