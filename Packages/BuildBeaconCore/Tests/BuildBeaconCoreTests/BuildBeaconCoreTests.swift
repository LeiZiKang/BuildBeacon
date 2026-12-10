import CryptoKit
import Foundation
import XCTest
@testable import BuildBeaconCore

final class BuildBeaconCoreTests: XCTestCase {
    func testES256JWTGenerationProducesValidThreePartToken() throws {
        let key = P256.Signing.PrivateKey()
        let creds = ASCCredentials(
            issuerID: "11111111-2222-3333-4444-555555555555",
            keyID: "ABC123DEF4",
            privateKeyPEM: key.pemRepresentation
        )
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let token = try ASCJWTGenerator.makeToken(credentials: creds, now: now, lifetime: 900)
        let parts = token.split(separator: ".")
        XCTAssertEqual(parts.count, 3)

        // Verify signature using the matching public key.
        let signingInput = Data("\(parts[0]).\(parts[1])".utf8)
        let sigData = try XCTUnwrap(decodeBase64URL(String(parts[2])))
        let signature = try P256.Signing.ECDSASignature(rawRepresentation: sigData)
        XCTAssertTrue(key.publicKey.isValidSignature(signature, for: signingInput))
    }

    func testASCBuildRunsDecodingMapsStatesWorkflowsAndBranches() throws {
        let json = """
        {
          "data": [
            {
              "id": "run-1",
              "attributes": {
                "number": 14,
                "createdDate": "2026-12-10T04:00:00.000Z",
                "startedDate": "2026-12-10T04:00:12.000Z",
                "executionProgress": "RUNNING",
                "sourceCommit": {
                  "commitSha": "194a81c999",
                  "message": "Improve drag engine\\nDetailed body"
                }
              },
              "relationships": {
                "workflow": { "data": { "id": "wf-1" } },
                "sourceBranchOrTag": { "data": { "id": "br-1" } }
              }
            },
            {
              "id": "run-2",
              "attributes": {
                "number": 13,
                "createdDate": "2026-12-10T03:10:00.000Z",
                "startedDate": "2026-12-10T03:10:15.000Z",
                "finishedDate": "2026-12-10T03:14:25.000Z",
                "executionProgress": "COMPLETE",
                "completionStatus": "SUCCEEDED"
              }
            }
          ],
          "included": [
            { "id": "wf-1", "type": "ciWorkflows", "attributes": { "name": "Default | Archive iOS" } },
            { "id": "br-1", "type": "scmGitReferences", "attributes": { "name": "main" } }
          ]
        }
        """
        let product = ASCProduct(id: "prod-1", name: "Kestrel Notes")
        let runs = try ASCClient.decodeBuildRuns(from: Data(json.utf8), product: product)
        XCTAssertEqual(runs.count, 2)
        XCTAssertEqual(runs[0].state, .running)
        XCTAssertEqual(runs[0].workflowName, "Default | Archive iOS")
        XCTAssertEqual(runs[0].branch, "main")
        XCTAssertEqual(runs[0].shortSHA, "194a81c")
        XCTAssertEqual(runs[0].commitMessage, "Improve drag engine")
        XCTAssertEqual(runs[1].state, .succeeded)
        XCTAssertEqual(runs[1].formattedDuration(), "4m 10s")
    }

    func testGitHubCheckRunsDecoderFiltersOnlyXcodeCloudChecks() throws {
        let json = """
        {
          "check_runs": [
            {
              "id": 101,
              "name": "Kestrel | Default | Archive - iOS",
              "head_sha": "abc1234567",
              "status": "in_progress",
              "conclusion": null,
              "started_at": "2026-12-10T04:00:00Z",
              "details_url": "https://appstoreconnect.apple.com/teams/xyz/apps/123/ci/builds/1",
              "app": { "slug": "xcode-cloud" }
            },
            {
              "id": 102,
              "name": "SwiftLint",
              "head_sha": "abc1234567",
              "status": "completed",
              "conclusion": "success",
              "details_url": "https://github.com/example/kestrel/actions/runs/1",
              "app": { "slug": "github-actions" }
            }
          ]
        }
        """
        let runs = try GitHubChecksProvider.decodeCheckRuns(
            from: Data(json.utf8),
            repoName: "Kestrel",
            repoID: "example/kestrel",
            branch: "main"
        )
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].state, .running)
        XCTAssertEqual(runs[0].projectName, "Kestrel")
    }

    func testDashboardSummaryAndProjectGroupingPrioritizeActiveThenFailed() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let runs = SampleBuildFixtures.activeBoard(now: now)
        let summary = DashboardSummary.from(runs: runs)
        XCTAssertEqual(summary.runningCount, 2)
        XCTAssertEqual(summary.queuedCount, 1)
        XCTAssertEqual(summary.activeCount, 3)
        XCTAssertEqual(summary.failedLatestProjects, 1)
        XCTAssertEqual(summary.menuBarBadgeText, "3")
        XCTAssertEqual(summary.headline, "2 running · 1 queued")

        let groups = ProjectBuildGroup.group(runs)
        // Active projects come first, followed by failed, then succeeded.
        XCTAssertEqual(groups.prefix(3).filter { $0.activeCount > 0 }.count, 3)
        XCTAssertEqual(groups[3].projectName, "Loom Camera")
        XCTAssertTrue(groups[3].hasFailure)
    }

    func testTransitionDetectorEmitsOnlyActiveToTerminalChanges() {
        let now = Date()
        let prev = [
            CloudBuildRun(id: "a", projectID: "p1", projectName: "Kestrel", workflowName: "CI", state: .running, createdAt: now, source: .appStoreConnect),
            CloudBuildRun(id: "b", projectID: "p2", projectName: "Pebble", workflowName: "CI", state: .succeeded, createdAt: now, source: .appStoreConnect)
        ]
        let curr = [
            CloudBuildRun(id: "a", projectID: "p1", projectName: "Kestrel", workflowName: "CI", state: .succeeded, createdAt: now, source: .appStoreConnect),
            CloudBuildRun(id: "b", projectID: "p2", projectName: "Pebble", workflowName: "CI", state: .succeeded, createdAt: now, source: .appStoreConnect)
        ]
        let events = BuildTransitionDetector.detectCompletions(previous: prev, current: curr)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].build.id, "a")
        XCTAssertEqual(events[0].previousState, .running)
    }

    private func decodeBase64URL(_ input: String) -> Data? {
        var base64 = input
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: base64)
    }
}
