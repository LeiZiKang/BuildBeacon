import Foundation
import XCTest
@testable import BuildBeaconCore

final class GitHubChecksProviderTests: XCTestCase {
    func testCheckSuitesSynthesizeQueuedBuildOnlyForProvenReposAndFreshSuites() throws {
        let suiteJSON = """
        {
          "check_suites": [
            {
              "id": 9001,
              "head_branch": "main",
              "head_sha": "39d8ac7ce7dd",
              "status": "queued",
              "conclusion": null,
              "created_at": "2026-12-10T06:13:13Z",
              "updated_at": "2026-12-10T06:13:13Z",
              "app": { "slug": "xcode-cloud", "name": "Xcode Cloud" },
              "head_commit": { "message": "Ship feature update\\nDetails" }
            },
            {
              "id": 9002,
              "head_branch": "main",
              "head_sha": "39d8ac7ce7dd",
              "status": "completed",
              "conclusion": "success",
              "created_at": "2026-12-10T06:13:13Z",
              "app": { "slug": "github-actions", "name": "GitHub Actions" }
            }
          ]
        }
        """
        let suites = try GitHubChecksProvider.decodeCheckSuites(
            from: Data(suiteJSON.utf8),
            repoName: "Kestrel",
            repoID: "example/kestrel",
            branch: "main"
        )
        XCTAssertEqual(suites.count, 1)
        XCTAssertEqual(suites[0].state, .queued)
        XCTAssertEqual(suites[0].commitMessage, "Ship feature update")

        let freshNow = ISO8601DateFormatter().date(from: "2026-12-10T06:15:00Z")!
        let staleNow = ISO8601DateFormatter().date(from: "2026-12-10T07:00:00Z")!

        // Phantom stub suite on a repo with zero historical Xcode Cloud runs must be ignored.
        let phantom = GitHubChecksProvider.mergeCheckRunsAndSuites(
            runs: [],
            suites: suites,
            hasHistoricalRuns: false,
            now: freshNow
        )
        XCTAssertTrue(phantom.isEmpty)

        // Fresh queued suite on a proven Xcode Cloud repo must surface immediately.
        let queuedOnly = GitHubChecksProvider.mergeCheckRunsAndSuites(
            runs: [],
            suites: suites,
            hasHistoricalRuns: true,
            now: freshNow
        )
        XCTAssertEqual(queuedOnly.count, 1)
        XCTAssertEqual(queuedOnly[0].state, .queued)

        // Stale empty queued suite (>15m, e.g. ignored doc commit) must not stay stuck as Queued.
        let staleSkipped = GitHubChecksProvider.mergeCheckRunsAndSuites(
            runs: [],
            suites: suites,
            hasHistoricalRuns: true,
            now: staleNow
        )
        XCTAssertTrue(staleSkipped.isEmpty)

        // Once Xcode Cloud creates an active check-run for the same SHA, don't duplicate —
        // enrich the check-run with the commit message instead.
        let activeRun = CloudBuildRun(
            id: "gh-501",
            projectID: "example/kestrel",
            projectName: "Kestrel",
            workflowName: "Kestrel | Default | Archive - iOS",
            state: .running,
            branch: "main",
            commitSHA: "39d8ac7ce7dd",
            createdAt: freshNow,
            source: .githubChecks
        )
        let merged = GitHubChecksProvider.mergeCheckRunsAndSuites(
            runs: [activeRun],
            suites: suites,
            hasHistoricalRuns: true,
            now: freshNow
        )
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].id, "gh-501")
        XCTAssertEqual(merged[0].commitMessage, "Ship feature update")
    }

    func testProjectHistoryMetricsAndDeduplication() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let runs = SampleBuildFixtures.projectHistory(now: now)
        // 5 succeeded, 1 failed, 1 running, 1 canceled -> 5/6 success rate
        let rate = ProjectBuildGroup.successRate(for: runs)
        XCTAssertNotNil(rate)
        XCTAssertEqual(rate ?? 0, 5.0 / 6.0, accuracy: 0.001)

        let avg = ProjectBuildGroup.averageDuration(for: runs, now: now)
        XCTAssertNotNil(avg)
        XCTAssertGreaterThan(avg ?? 0, 200)

        // Duplicate run without commit message should yield to richer copy.
        let bareCopy = CloudBuildRun(
            id: "run-kestrel-41",
            projectID: "proj-kestrel",
            projectName: "Kestrel Notes",
            workflowName: "Archive - iOS & TestFlight",
            state: .succeeded,
            createdAt: now.addingTimeInterval(-5420),
            source: .githubChecks
        )
        let deduped = BuildMonitorStore.deduplicateAndSortHistory([bareCopy] + runs)
        XCTAssertEqual(deduped.count, runs.count)
        let match = deduped.first { $0.id == "run-kestrel-41" }
        XCTAssertEqual(match?.commitMessage, "Fix iCloud merge conflict badge layout")
    }
}
