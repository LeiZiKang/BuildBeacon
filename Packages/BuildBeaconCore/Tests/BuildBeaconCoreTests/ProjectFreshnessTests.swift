import Foundation
import XCTest
@testable import BuildBeaconCore

final class ProjectFreshnessTests: XCTestCase {
    func testClassifyErrorDistinguishesASCAuthExpirationFromTransientFailure() {
        XCTAssertEqual(
            FreshnessTracker.classify(error: ASCClientError.httpError(401, "Unauthorized")),
            .authExpired
        )
        XCTAssertEqual(
            FreshnessTracker.classify(error: ASCClientError.httpError(403, "Forbidden")),
            .authExpired
        )
        XCTAssertEqual(
            FreshnessTracker.classify(error: ASCJWTError.invalidPEMKey),
            .authExpired
        )
        XCTAssertEqual(
            FreshnessTracker.classify(error: ASCClientError.httpError(500, "Server error")),
            .refreshFailed
        )
    }

    func testMarkingSourceStalePreservesLastCheckedAtAndDowngradesSummaryFromAllClear() {
        let checkedAt = Date(timeIntervalSince1970: 1_765_000_000)
        let runs = [
            CloudBuildRun(
                id: "asc-1",
                projectID: "proj-alpha",
                projectName: "Alpha",
                workflowName: "Archive iOS",
                buildNumber: 12,
                state: .succeeded,
                branch: "main",
                createdAt: checkedAt.addingTimeInterval(-300),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "asc-2",
                projectID: "proj-beta",
                projectName: "Beta",
                workflowName: "Archive macOS",
                buildNumber: 9,
                state: .succeeded,
                branch: "main",
                createdAt: checkedAt.addingTimeInterval(-600),
                source: .appStoreConnect
            )
        ]

        // Initial successful poll marks every project fresh at checkedAt.
        let fresh = FreshnessTracker.applyingFreshRuns(runs, checkedAt: checkedAt, existing: [:])
        let liveSummary = DashboardSummary.from(runs: runs, freshness: fresh)
        XCTAssertFalse(liveSummary.isAllStale)
        XCTAssertEqual(liveSummary.staleProjects, 0)
        XCTAssertEqual(liveSummary.headline, "All clear across 2 projects")

        // When ASC auth expires later, cached green builds become explicitly stale
        // while preserving each project's original lastCheckedAt timestamp.
        let laterFailureTime = checkedAt.addingTimeInterval(900)
        let stale = FreshnessTracker.markingSourceStale(
            existing: fresh,
            builds: runs,
            source: .appStoreConnect,
            reason: .authExpired,
            errorMessage: "HTTP 401",
            fallbackCheckedAt: laterFailureTime
        )

        for group in ProjectBuildGroup.group(runs) {
            let entry = stale[group.projectID]
            XCTAssertEqual(entry?.lastCheckedAt, checkedAt)
            XCTAssertEqual(entry?.staleReason, .authExpired)
            XCTAssertEqual(entry?.isStale, true)
        }

        let staleSummary = DashboardSummary.from(runs: runs, freshness: stale)
        XCTAssertTrue(staleSummary.isAllStale)
        XCTAssertTrue(staleSummary.hasAuthExpiration)
        XCTAssertEqual(staleSummary.staleProjects, 2)
        XCTAssertEqual(staleSummary.headline, "ASC auth expired · Stale")
        XCTAssertNil(staleSummary.menuBarBadgeText)

        // A subsequent successful refresh clears stale state and advances lastCheckedAt.
        let recoveredAt = checkedAt.addingTimeInterval(1200)
        let recovered = FreshnessTracker.applyingFreshRuns(runs, checkedAt: recoveredAt, existing: stale)
        XCTAssertEqual(recovered["proj-alpha"]?.lastCheckedAt, recoveredAt)
        XCTAssertNil(recovered["proj-alpha"]?.staleReason)
        let recoveredSummary = DashboardSummary.from(runs: runs, freshness: recovered)
        XCTAssertFalse(recoveredSummary.isAllStale)
        XCTAssertEqual(recoveredSummary.headline, "All clear across 2 projects")
    }

    func testMarkingASCStaleLeavesFreshGitHubProjectsUnaffected() {
        let checkedAt = Date(timeIntervalSince1970: 1_765_000_000)
        let mixedRuns = SampleBuildFixtures.allClearBoard(now: checkedAt)
        let fresh = FreshnessTracker.applyingFreshRuns(mixedRuns, checkedAt: checkedAt, existing: [:])

        let partial = FreshnessTracker.markingSourceStale(
            existing: fresh,
            builds: mixedRuns,
            source: .appStoreConnect,
            reason: .authExpired,
            errorMessage: "HTTP 401",
            fallbackCheckedAt: checkedAt.addingTimeInterval(300)
        )

        let summary = DashboardSummary.from(runs: mixedRuns, freshness: partial)
        XCTAssertFalse(summary.isAllStale)
        XCTAssertTrue(summary.hasAuthExpiration)
        XCTAssertEqual(summary.staleProjects, 1)
        XCTAssertEqual(summary.headline, "1 stale · 2 projects")
    }

    func testBeaconStateSnapshotDecodesLegacyJSONAndRoundTripsProjectFreshness() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appending(path: "buildbeacon-freshness-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let bus = AgentEventBus(baseDirectory: tempDir)
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let runs = SampleBuildFixtures.allClearBoard(now: now)
        let stale = FreshnessTracker.markingSourceStale(
            existing: FreshnessTracker.applyingFreshRuns(runs, checkedAt: now, existing: [:]),
            builds: runs,
            source: .appStoreConnect,
            reason: .authExpired,
            errorMessage: "Token rejected",
            fallbackCheckedAt: now
        )

        try bus.writeSnapshot(builds: runs, updatedAt: now, projectFreshness: stale)
        let restored = try XCTUnwrap(bus.readSnapshot())
        XCTAssertEqual(restored.projectFreshness?["proj-kestrel"]?.staleReason, .authExpired)
        XCTAssertEqual(restored.projectFreshness?["proj-kestrel"]?.lastCheckedAt, now)

        // Legacy state.json without projectFreshness still decodes cleanly and seeds lastCheckedAt.
        let legacyJSON = """
        {
          "builds": [],
          "failedLatestProjects": 0,
          "queuedCount": 0,
          "runningCount": 0,
          "totalProjects": 0,
          "updatedAt": "2026-12-10T18:00:00Z"
        }
        """
        let decodedLegacy = try AgentEventBus.makeDecoder().decode(
            BeaconStateSnapshot.self,
            from: Data(legacyJSON.utf8)
        )
        XCTAssertNil(decodedLegacy.projectFreshness)
        XCTAssertTrue(FreshnessTracker.seedFromSnapshot(decodedLegacy).isEmpty)
    }
}
