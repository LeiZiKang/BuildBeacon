import Foundation
import XCTest
@testable import BuildBeaconCore

final class BuildRunDetailTests: XCTestCase {
    func testASCDecodeBuildActionDetailsMapsRunningQueuedAndCompletedActions() throws {
        let json = """
        {
          "data": [
            {
              "id": "act-1",
              "attributes": {
                "name": "Archive - iOS",
                "actionType": "ARCHIVE",
                "executionProgress": "COMPLETE",
                "completionStatus": "SUCCEEDED",
                "startedDate": "2026-12-11T14:00:00Z",
                "finishedDate": "2026-12-11T14:02:15Z",
                "issueCounts": { "errors": 0, "warnings": 2, "testFailures": 0, "analyzerWarnings": 1 }
              }
            },
            {
              "id": "act-2",
              "attributes": {
                "name": "Test - Unit Tests",
                "actionType": "TEST",
                "executionProgress": "RUNNING",
                "startedDate": "2026-12-11T14:02:16Z",
                "issueCounts": { "errors": 0, "warnings": 0, "testFailures": 0, "analyzerWarnings": 0 }
              }
            }
          ]
        }
        """

        let actions = try ASCClient.decodeBuildActionDetails(from: Data(json.utf8))
        XCTAssertEqual(actions.count, 2)
        XCTAssertEqual(actions[0].state, .succeeded)
        XCTAssertEqual(actions[0].warningCount, 2)
        XCTAssertEqual(actions[0].analyzerWarningCount, 1)
        XCTAssertEqual(actions[0].formattedDuration(), "2m 15s")
        XCTAssertEqual(actions[1].state, .running)
        XCTAssertNil(actions[1].finishedAt)
    }

    func testGitHubActionsDecodeJobsDetailExtractsLiveRunningStepsAndDurations() throws {
        let json = """
        {
          "jobs": [
            {
              "id": 501,
              "name": "build",
              "status": "in_progress",
              "conclusion": null,
              "started_at": "2026-12-11T14:00:00Z",
              "html_url": "https://github.com/kestrel-lab/atelier-web/actions/runs/9001/job/501",
              "steps": [
                {
                  "number": 1,
                  "name": "Checkout",
                  "status": "completed",
                  "conclusion": "success",
                  "started_at": "2026-12-11T14:00:00Z",
                  "completed_at": "2026-12-11T14:00:03Z"
                },
                {
                  "number": 2,
                  "name": "npm run build",
                  "status": "in_progress",
                  "conclusion": null,
                  "started_at": "2026-12-11T14:00:03Z"
                },
                {
                  "number": 3,
                  "name": "Upload artifact",
                  "status": "queued",
                  "conclusion": null
                }
              ]
            }
          ]
        }
        """

        let now = Date(timeIntervalSince1970: 1_797_000_020)
        let run = CloudBuildRun(
            id: "gha-9001",
            projectID: "gha:kestrel-lab/atelier-web",
            projectName: "atelier-web",
            workflowName: "Deploy GitHub Pages",
            buildNumber: 64,
            state: .running,
            branch: "main",
            commitSHA: "e73c02b1",
            createdAt: now,
            source: .githubActions
        )

        let detail = try GitHubActionsProvider.decodeJobsDetail(from: Data(json.utf8), run: run, now: now)
        XCTAssertEqual(detail.actions.count, 1)
        XCTAssertEqual(detail.actions[0].state, .running)
        XCTAssertEqual(detail.actions[0].steps.count, 3)
        XCTAssertEqual(detail.actions[0].steps[0].state, .succeeded)
        XCTAssertEqual(detail.actions[0].steps[0].formattedDuration(), "3s")
        XCTAssertEqual(detail.actions[0].steps[1].state, .running)
        XCTAssertEqual(detail.actions[0].steps[2].state, .queued)

        let summary = detail.formattedSummary(for: run, now: now)
        XCTAssertTrue(summary.contains("Jobs (1):"))
        XCTAssertTrue(summary.contains("npm run build"))
    }
}
