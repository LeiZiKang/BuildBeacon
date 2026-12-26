import Foundation
import XCTest
@testable import BuildBeaconCore

final class GitHubActionsProviderTests: XCTestCase {
    func testNormalizeRepoSlugAcceptsPlainSlugsAndURLsAndRejectsInvalidInput() {
        XCTAssertEqual(GitHubActionsProvider.normalizeRepoSlug("octocat/portfolio"), "octocat/portfolio")
        XCTAssertEqual(
            GitHubActionsProvider.normalizeRepoSlug("https://github.com/octocat/portfolio.git"),
            "octocat/portfolio"
        )
        XCTAssertEqual(
            GitHubActionsProvider.normalizeRepoSlug("  github.com/octocat/my-site/  "),
            "octocat/my-site"
        )
        XCTAssertNil(GitHubActionsProvider.normalizeRepoSlug(""))
        XCTAssertNil(GitHubActionsProvider.normalizeRepoSlug("only-one-segment"))
        XCTAssertNil(GitHubActionsProvider.normalizeRepoSlug("../evil/repo"))
        XCTAssertNil(GitHubActionsProvider.normalizeRepoSlug("owner/repo/extra"))
        XCTAssertNil(GitHubActionsProvider.normalizeRepoSlug("owner/repo with space"))
    }

    func testDecodeAvailableReposParsesMetadata() throws {
        let json = """
        [
          {
            "nameWithOwner": "kestrel-lab/atelier-web",
            "name": "atelier-web",
            "isPrivate": false,
            "pushedAt": "2026-12-11T12:00:00Z",
            "defaultBranchRef": { "name": "main" }
          },
          {
            "nameWithOwner": "kestrel-lab/private-site",
            "name": "private-site",
            "isPrivate": true,
            "defaultBranchRef": { "name": "production" }
          }
        ]
        """
        let repos = try GitHubActionsProvider.decodeAvailableRepos(from: Data(json.utf8))
        XCTAssertEqual(repos.count, 2)
        XCTAssertEqual(repos[0].id, "kestrel-lab/atelier-web")
        XCTAssertEqual(repos[0].defaultBranch, "main")
        XCTAssertFalse(repos[0].isPrivate)
        XCTAssertTrue(repos[1].isPrivate)
        XCTAssertEqual(repos[1].defaultBranch, "production")
    }

    func testDecodeWorkflowRunsMapsStatesMetadataAndSource() throws {
        let json = """
        {
          "workflow_runs": [
            {
              "id": 9001,
              "name": "Deploy GitHub Pages",
              "display_title": "Update hero copy and resume link",
              "run_number": 48,
              "head_branch": "main",
              "head_sha": "abc123456789",
              "status": "in_progress",
              "conclusion": null,
              "created_at": "2026-12-11T14:00:00Z",
              "run_started_at": "2026-12-11T14:00:05Z",
              "updated_at": "2026-12-11T14:00:35Z",
              "html_url": "https://github.com/kestrel-lab/atelier-web/actions/runs/9001"
            },
            {
              "id": 9000,
              "name": "Deploy GitHub Pages",
              "run_number": 47,
              "head_branch": "main",
              "head_sha": "def987654321",
              "status": "completed",
              "conclusion": "failure",
              "created_at": "2026-12-11T13:00:00Z",
              "run_started_at": "2026-12-11T13:00:03Z",
              "updated_at": "2026-12-11T13:01:12Z",
              "html_url": "https://github.com/kestrel-lab/atelier-web/actions/runs/9000",
              "head_commit": { "message": "Fix broken Vite asset path\\n\\nDetailed body" }
            }
          ]
        }
        """

        let runs = try GitHubActionsProvider.decodeWorkflowRuns(
            from: Data(json.utf8),
            repoFullName: "kestrel-lab/atelier-web"
        )
        XCTAssertEqual(runs.count, 2)

        XCTAssertEqual(runs[0].id, "gha-9001")
        XCTAssertEqual(runs[0].projectID, "gha:kestrel-lab/atelier-web")
        XCTAssertEqual(runs[0].projectName, "atelier-web")
        XCTAssertEqual(runs[0].workflowName, "Deploy GitHub Pages")
        XCTAssertEqual(runs[0].buildNumber, 48)
        XCTAssertEqual(runs[0].state, .running)
        XCTAssertEqual(runs[0].source, .githubActions)
        XCTAssertNil(runs[0].finishedAt)

        XCTAssertEqual(runs[1].id, "gha-9000")
        XCTAssertEqual(runs[1].state, .failed)
        XCTAssertEqual(runs[1].commitMessage, "Fix broken Vite asset path")
        XCTAssertNotNil(runs[1].finishedAt)
        XCTAssertTrue(runs[1].matchesSearch("actions"))
    }

    func testDecodeJobsDiagnosticsExtractsFailedStepsAndErrorLogLines() throws {
        let jobsJSON = """
        {
          "jobs": [
            {
              "id": 701,
              "name": "build",
              "status": "completed",
              "conclusion": "failure",
              "steps": [
                { "name": "Checkout", "status": "completed", "conclusion": "success", "number": 1 },
                { "name": "Build static site", "status": "completed", "conclusion": "failure", "number": 2 }
              ]
            },
            {
              "id": 702,
              "name": "deploy",
              "status": "completed",
              "conclusion": "skipped",
              "steps": []
            }
          ]
        }
        """

        let failedLog = """
        build\tBuild static site\t2026-12-11T13:01:02.123456Z \u{001B}[31mError: Failed to resolve import './Hero.tsx'\u{001B}[0m
        build\tBuild static site\t2026-12-11T13:01:02.456789Z ##[error]Process completed with exit code 1.
        """

        let run = CloudBuildRun(
            id: "gha-9000",
            projectID: "gha:kestrel-lab/atelier-web",
            projectName: "atelier-web",
            workflowName: "Deploy GitHub Pages",
            buildNumber: 47,
            state: .failed,
            branch: "main",
            commitSHA: "def9876",
            createdAt: Date(timeIntervalSince1970: 1_765_000_000),
            webURL: URL(string: "https://github.com/kestrel-lab/atelier-web/actions/runs/9000"),
            source: .githubActions
        )

        let diag = try GitHubActionsProvider.decodeJobsDiagnostics(
            from: Data(jobsJSON.utf8),
            run: run,
            failedLogText: failedLog,
            now: Date(timeIntervalSince1970: 1_765_000_100)
        )

        XCTAssertEqual(diag.source, .githubActions)
        XCTAssertEqual(diag.failedActions.count, 1)
        XCTAssertEqual(diag.failedActions[0].name, "build")
        XCTAssertEqual(diag.errorIssues.count, 1)
        XCTAssertEqual(diag.oneLineSummary, "Error: Failed to resolve import './Hero.tsx'")
        XCTAssertFalse(diag.rawSummary?.contains("exit code") == true)
        XCTAssertTrue(diag.rawSummary?.contains("Failed to resolve import './Hero.tsx'") == true)
        XCTAssertFalse(diag.rawSummary?.contains("\u{001B}[31m") == true)
        XCTAssertTrue(diag.formattedReport.contains("GitHub Actions"))
    }

    private var failedRun: CloudBuildRun {
        CloudBuildRun(id: "gha-42", projectID: "gha:demo/atlas", projectName: "atlas",
                      workflowName: "CI", state: .failed, createdAt: Date(), source: .githubActions)
    }

    func testRunnerCancellationFetchesAtMostFourAnnotationsAndPreservesSourceLocations() async throws {
        let run = failedRun
        let jobs = (1...5).map { #"{"id":\#($0),"name":"job-\#($0)","conclusion":"cancelled","steps":[]}"# }
        let data = Data(#"{"jobs":[{"id":0,"name":"lint","conclusion":"success"},\#(jobs.joined(separator: ","))]}"#.utf8)
        let report = try await GitHubActionsProvider.fetchJobReport(for: run, now: Date(), allowLogOnly: false) { args in
            if args.first == "run" { return Data() }
            if args.last?.contains("/jobs?") == true { return data }
            let ids = (1...4).filter { args == ["api", "repos/demo/atlas/check-runs/\($0)/annotations?per_page=20"] }
            let id = try XCTUnwrap(ids.first)
            if id == 1 {
                return Data("""
                [{"annotation_level":"failure","message":"Runner was not acquired","path":".github","start_line":1},
                 {"annotation_level":"notice","message":"Ignored"}]
                """.utf8)
            }
            if id == 2 { throw GitHubChecksError.commandFailed("Unavailable") }
            return Data(#"[{"annotation_level":"warning","message":"Unused","path":"Sources/App.swift","start_line":5}]"#.utf8)
        }
        XCTAssertEqual(report.diagnostics.failedActions.count, 5)
        XCTAssertTrue(report.diagnostics.failedActions.allSatisfy { $0.completionStatus == "FAILED" && $0.errorCount == 1 })
        XCTAssertEqual(report.detail.actions.first?.state, .succeeded)
        XCTAssertEqual(report.detail.totalErrorCount, 5)
        XCTAssertEqual(report.diagnostics.oneLineSummary, "Runner was not acquired")
        XCTAssertEqual(report.detail.issues, report.diagnostics.issues)
        XCTAssertEqual(report.detail.warningIssues.map(\.locationLabel), ["Sources/App.swift:5", "Sources/App.swift:5"])
    }

    func testStartupFailureDoesNotPromoteCancelledSibling() throws {
        let data = Data("""
        {"jobs":[{"id":1,"name":"test","status":"completed","conclusion":"startup_failure"},
                 {"id":2,"name":"deploy","status":"completed","conclusion":"cancelled"}]}
        """.utf8)
        let diag = try GitHubActionsProvider.decodeJobsDiagnostics(from: data, run: failedRun)
        let detail = try GitHubActionsProvider.decodeJobsDetail(from: data, run: failedRun)
        XCTAssertEqual(diag.actions.map(\.completionStatus), ["FAILED", "CANCELLED"])
        XCTAssertEqual(detail.actions.map(\.state), [.failed, .canceled])
    }

    func testWatchMatchesActionsRepositoryWithOrWithoutPrefix() {
        XCTAssertTrue(AgentWatchRule(agentLabel: "Test", project: "Demo/Atlas").matches(failedRun))
        XCTAssertTrue(AgentWatchRule(agentLabel: "Test", project: "gha:demo/atlas").matches(failedRun))
        XCTAssertFalse(AgentWatchRule(agentLabel: "Test", project: "other/atlas").matches(failedRun))
    }

    func testOnlyUnexplainedJobsGetStepFallbacks() async throws {
        let jobs = Data("""
        {"jobs":[{"id":1,"name":"test","conclusion":"failure","steps":[{"name":"Run","conclusion":"failure"}]},
                 {"id":2,"name":"publish","conclusion":"failure","steps":[{"name":"Ship","conclusion":"failure"}]}]}
        """.utf8)
        let log = "test\tRun\t##[error]Process completed with exit code 23."
        let report = try await GitHubActionsProvider.fetchJobReport(for: failedRun, now: Date(), allowLogOnly: true) { args in
            if args.first == "run" { return Data(log.utf8) }
            if args.last?.contains("/jobs?") == true { return jobs }
            if args.last?.contains("/1/annotations") == true {
                return Data(#"[{"annotation_level":"failure","message":"Missing dependency"}]"#.utf8)
            }
            return Data("[]".utf8)
        }
        XCTAssertEqual(Set(report.detail.errorIssues.map(\.message)), ["Missing dependency", "Step 'Ship' failed"])
        XCTAssertEqual(report.diagnostics.oneLineSummary, "Missing dependency (+1 more)")
        let detail = try GitHubActionsProvider.decodeJobsDetail(
            from: jobs, run: failedRun, failedLogText: "test\tRun\t##[error]Invalid input\n\(log)"
        )
        XCTAssertEqual(Set(detail.errorIssues.map(\.message)), ["Invalid input", "Step 'Ship' failed"])
    }

    @MainActor
    func testMonitorPreferencesBackwardCompatibilityAndRepoManagement() throws {
        let legacyJSON = #"{"useAppStoreConnect":true,"useGitHubFallback":true,"displayMode":"dockOnly"}"#
        let decoded = try JSONDecoder().decode(MonitorPreferences.self, from: Data(legacyJSON.utf8))
        XCTAssertTrue(decoded.useGitHubActions)
        XCTAssertEqual(decoded.githubActionsRepos, [])

        let suiteName = "buildbeacon.gha.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = BuildMonitorStore(defaults: defaults, previewBuilds: [])
        XCTAssertNotNil(store.addGitHubActionsRepo("not-a-valid-slug"))
        XCTAssertNil(store.addGitHubActionsRepo("https://github.com/octocat/portfolio.git"))
        XCTAssertTrue(store.isTrackingGitHubActionsRepo("OCTOCAT/PORTFOLIO"))

        // Duplicate add is ignored case-insensitively.
        XCTAssertNil(store.addGitHubActionsRepo("OCTOCAT/portfolio"))
        XCTAssertEqual(store.preferences.githubActionsRepos, ["octocat/portfolio"])

        store.toggleGitHubActionsRepo("octocat/portfolio")
        XCTAssertEqual(store.preferences.githubActionsRepos, [])
    }

    func testDashboardSummaryPrefersGitHubGlyphOnlyWhenGitHubActionsExclusivelyActiveOrFailed() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let ghaRunning = CloudBuildRun(
            id: "gha-1", projectID: "gha:demo/portfolio", projectName: "portfolio",
            workflowName: "Deploy Pages", state: .running, createdAt: now, source: .githubActions
        )
        let xcSuccess = CloudBuildRun(
            id: "xc-1", projectID: "p-1", projectName: "Kestrel",
            workflowName: "Archive", state: .succeeded, createdAt: now, source: .appStoreConnect
        )
        let xcRunning = CloudBuildRun(
            id: "xc-2", projectID: "p-1", projectName: "Kestrel",
            workflowName: "Archive", state: .running, createdAt: now, source: .appStoreConnect
        )
        let ghaFailed = CloudBuildRun(
            id: "gha-2", projectID: "gha:demo/portfolio", projectName: "portfolio",
            workflowName: "Deploy Pages", state: .failed, createdAt: now, source: .githubActions
        )

        // Only GitHub Actions running -> GitHub glyph
        XCTAssertTrue(DashboardSummary.from(runs: [ghaRunning, xcSuccess]).prefersGitHubGlyph)
        // Mixed running -> Cloud glyph
        XCTAssertFalse(DashboardSummary.from(runs: [ghaRunning, xcRunning]).prefersGitHubGlyph)
        // Idle all-clear -> Cloud glyph
        XCTAssertFalse(DashboardSummary.from(runs: [xcSuccess]).prefersGitHubGlyph)
        // Idle with only GitHub Actions failing -> GitHub glyph
        XCTAssertTrue(DashboardSummary.from(runs: [ghaFailed, xcSuccess]).prefersGitHubGlyph)
    }

    func testGitHubProcessInheritsHomeForAuthentication() async throws {
        let expected = try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"])
        let output = try await GitHubChecksProvider().runProcess(
            executable: "/usr/bin/printenv", arguments: ["HOME"]
        )
        XCTAssertTrue(String(decoding: output, as: UTF8.self).trimmingCharacters(in: .newlines) == expected)
    }

    func testChildCommandRespectsExplicitHookEnvironment() async throws {
        let output = try await ChildCommand.run(
            "/usr/bin/printenv", arguments: ["BUILDBEACON_EVENT"],
            environment: ["BUILDBEACON_EVENT": "synthetic"]
        )
        XCTAssertEqual(String(decoding: output, as: UTF8.self), "synthetic\n")
    }

    func testRunProcessHandlesLargeOutputOverPipeBufferWithoutDeadlock() async throws {
        let runner = GitHubChecksProvider()
        let data = try await runner.runProcess(
            executable: "/usr/bin/python3",
            arguments: ["-c", "import sys; sys.stdout.write('A' * 200000)"],
            timeout: 10
        )
        XCTAssertEqual(data.count, 200_000)
    }

    func testRunProcessEnforcesTimeoutOnHangingCommand() async {
        let runner = GitHubChecksProvider()
        let started = Date()
        do {
            _ = try await runner.runProcess(executable: "/bin/sleep", arguments: ["10"], timeout: 0.4)
            XCTFail("Expected timeout error")
        } catch {
            let elapsed = Date().timeIntervalSince(started)
            XCTAssertLessThan(elapsed, 4.0)
            XCTAssertTrue(error.localizedDescription.lowercased().contains("timed out"))
        }
    }
}
