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

    /// Rich preview/test BuildRunDetail dataset covering running, failed, and succeeded builds.
    public static func buildDetail(for run: CloudBuildRun, now: Date = Date()) -> BuildRunDetail {
        if run.source == .githubActions {
            return BuildRunDetail(
                runID: run.id,
                fetchedAt: now,
                source: .githubActions,
                actions: [
                    BuildActionDetail(
                        id: "gha-job-build",
                        name: "build",
                        actionType: "JOB",
                        state: .running,
                        startedAt: now.addingTimeInterval(-42),
                        webURL: run.webURL,
                        steps: [
                            BuildStepDetail(id: "s1", number: 1, name: "Checkout repository", state: .succeeded, startedAt: now.addingTimeInterval(-42), finishedAt: now.addingTimeInterval(-40)),
                            BuildStepDetail(id: "s2", number: 2, name: "Setup Node 22 & pnpm cache", state: .succeeded, startedAt: now.addingTimeInterval(-40), finishedAt: now.addingTimeInterval(-32)),
                            BuildStepDetail(id: "s3", number: 3, name: "Build static portfolio bundle", state: .running, startedAt: now.addingTimeInterval(-32)),
                            BuildStepDetail(id: "s4", number: 4, name: "Upload GitHub Pages artifact", state: .queued)
                        ]
                    ),
                    BuildActionDetail(
                        id: "gha-job-deploy",
                        name: "deploy",
                        actionType: "JOB",
                        state: .queued,
                        webURL: run.webURL,
                        steps: [
                            BuildStepDetail(id: "s5", number: 1, name: "Deploy to GitHub Pages", state: .queued)
                        ]
                    )
                ]
            )
        }

        if run.state == .failed {
            let diag = failureDiagnostics(for: run, now: now)
            return BuildRunDetail(
                runID: run.id,
                fetchedAt: now,
                source: run.source,
                actions: diag.actions.map { action in
                    BuildActionDetail(
                        id: action.id,
                        name: action.name,
                        actionType: action.actionType,
                        state: action.didFail ? .failed : .succeeded,
                        startedAt: run.startedAt,
                        finishedAt: run.finishedAt,
                        errorCount: action.errorCount,
                        warningCount: action.warningCount,
                        testFailureCount: action.testFailureCount,
                        analyzerWarningCount: action.analyzerWarningCount
                    )
                },
                issues: diag.issues,
                testFailures: diag.testFailures,
                rawSummary: diag.rawSummary
            )
        }

        if run.state.isActive {
            return BuildRunDetail(
                runID: run.id,
                fetchedAt: now,
                source: run.source,
                actions: [
                    BuildActionDetail(
                        id: "act-analyze",
                        name: "Analyze - iOS",
                        actionType: "ANALYZE",
                        state: .succeeded,
                        startedAt: now.addingTimeInterval(-214),
                        finishedAt: now.addingTimeInterval(-172)
                    ),
                    BuildActionDetail(
                        id: "act-archive",
                        name: "Archive - iOS",
                        actionType: "ARCHIVE",
                        state: .running,
                        startedAt: now.addingTimeInterval(-172)
                    ),
                    BuildActionDetail(
                        id: "act-test",
                        name: "Test - Unit Tests",
                        actionType: "TEST",
                        state: .queued
                    )
                ]
            )
        }

        return BuildRunDetail(
            runID: run.id,
            fetchedAt: now,
            source: run.source,
            actions: [
                BuildActionDetail(
                    id: "act-ok-archive",
                    name: "Archive - iOS",
                    actionType: "ARCHIVE",
                    state: .succeeded,
                    startedAt: now.addingTimeInterval(-5400),
                    finishedAt: now.addingTimeInterval(-5180),
                    warningCount: 1
                ),
                BuildActionDetail(
                    id: "act-ok-test",
                    name: "Test - Unit Tests",
                    actionType: "TEST",
                    state: .succeeded,
                    startedAt: now.addingTimeInterval(-5180),
                    finishedAt: now.addingTimeInterval(-5012)
                )
            ],
            issues: [
                BuildIssueDiagnostic(
                    id: "warn-1",
                    actionName: "Archive - iOS",
                    issueType: .warning,
                    message: "'onChange(of:perform:)' was deprecated in iOS 17.0",
                    filePath: "Sources/Sync/ConflictBadgeView.swift",
                    lineNumber: 44
                )
            ]
        )
    }

    public static func computeBudgetSnapshot(
        budgetHours: Int = 25,
        resetDay: Int = 27,
        now: Date = Date()
    ) -> ComputeBudgetSnapshot {
        let cycle = ComputeCycleWindow.current(resetDay: resetDay, now: now)
        let breakdown = [
            ProjectComputeUsage(projectID: "proj-kestrel", projectName: "Kestrel Notes", computeSeconds: 5_220, runCount: 47),
            ProjectComputeUsage(projectID: "proj-loom", projectName: "Loom Camera", computeSeconds: 4_380, runCount: 42),
            ProjectComputeUsage(projectID: "proj-pebble", projectName: "Pebble Timer", computeSeconds: 3_360, runCount: 31),
            ProjectComputeUsage(projectID: "proj-harbor", projectName: "Harbor Weather", computeSeconds: 2_760, runCount: 26),
            ProjectComputeUsage(projectID: "proj-drift", projectName: "Drift Audio", computeSeconds: 2_220, runCount: 17)
        ]
        let used = breakdown.reduce(0.0) { $0 + $1.computeSeconds }
        let cal = Calendar(identifier: .gregorian)
        let dailyMinutes: [Double] = [6, 12, 0, 18, 9, 28, 14, 0, 22, 35, 19, 8, 31, 42, 27, 28]
        let idFmt = DateFormatter()
        idFmt.calendar = cal
        idFmt.locale = Locale(identifier: "en_US_POSIX")
        idFmt.dateFormat = "yyyy-MM-dd"
        let daily: [DailyComputeUsage] = dailyMinutes.enumerated().map { idx, mins in
            let dayDate = cal.date(byAdding: .day, value: -(dailyMinutes.count - 1 - idx), to: now) ?? now
            return DailyComputeUsage(
                id: idFmt.string(from: dayDate),
                date: dayDate,
                computeSeconds: mins * 60,
                runCount: mins > 0 ? max(1, Int((mins / 3.0).rounded())) : 0
            )
        }
        return ComputeBudgetSnapshot(
            updatedAt: now,
            cycleStart: cycle.start,
            nextReset: cycle.nextReset,
            budgetHours: budgetHours,
            usedSeconds: used,
            wallSeconds: used / 0.28,
            computeRatio: 0.28,
            isCalibrated: false,
            totalRuns: breakdown.reduce(0) { $0 + $1.runCount },
            projectBreakdown: breakdown,
            dailyBreakdown: daily,
            isEstimated: true
        )
    }
}
