import XCTest
@testable import BuildBeaconCore

final class ProjectFilterTests: XCTestCase {
    private func run(_ id: String, _ project: String, _ state: BuildState, time: TimeInterval = 10,
                     message: String? = nil) -> CloudBuildRun {
        CloudBuildRun(id: id, projectID: project, projectName: "Atlas", workflowName: "Test",
                      state: state, branch: "main", commitMessage: message,
                      createdAt: Date(timeIntervalSince1970: time),
                      source: project.hasPrefix("gha:") ? .githubActions : .appStoreConnect)
    }

    @MainActor
    func testSameNameMultiSelectionComposesWithStatusAndWatchSearch() {
        let store = BuildMonitorStore(previewBuilds: [
            run("1", "asc", .succeeded), run("2", "asc", .failed, time: 5),
            run("3", "gha:a/atlas", .queued), run("4", "gha:b/atlas", .running)
        ], previewWatches: [AgentWatchRule(agentLabel: "Verifier", project: "gha:a/atlas")])
        XCTAssertFalse(store.isFilteringProjects)
        store.toggleProjectFilter("asc")
        store.filter = .failed
        XCTAssertEqual(store.filteredBuilds.map(\.id), ["2"])
        XCTAssertEqual(store.summary.failedLatestProjects, 0)
        store.toggleProjectFilter("gha:a/atlas")
        XCTAssertEqual(store.listSummary.activeCount, 1)
        XCTAssertEqual(store.summary.activeCount, 2)
        XCTAssertEqual(store.filteredBuilds(for: .active).map(\.id), ["3"])
        XCTAssertEqual(store.filteredBuilds(for: .all).count, 3)
        store.searchQuery = " verifier "
        XCTAssertTrue(store.filteredBuilds.isEmpty)
        store.filter = .active
        XCTAssertEqual(store.projectGroups.map(\.id), ["gha:a/atlas"])
        XCTAssertEqual(store.availableProjects.map(\.id), ["gha:a/atlas", "gha:b/atlas", "asc"])
        store.clearProjectFilter()
        XCTAssertTrue(store.isSearching)
        XCTAssertEqual(store.filter, .active)
        store.showAllBuilds()
        XCTAssertFalse(store.hasFilters)
        XCTAssertEqual(store.filteredBuilds.count, 4)
    }

    @MainActor
    func testPruningAndRemovingLastChipRestoresAllProjects() {
        let store = BuildMonitorStore(previewBuilds: [
            run("1", "a", .succeeded), run("2", "b", .failed), run("3", "c", .running)
        ])
        store.setProjectFilter(["a", "b", "missing"])
        XCTAssertEqual(store.selectedProjectIDs, ["a", "b"])
        store.builds.removeFirst()
        XCTAssertEqual(store.selectedProjectIDs, ["b"])
        store.toggleProjectFilter("b")
        XCTAssertEqual(store.projectGroups.count, 2)
        store.toggleProjectFilter("b")
        store.builds = []
        XCTAssertFalse(store.isFilteringProjects)
        store.builds = [run("4", "z", .failed)]
        XCTAssertEqual(store.projectGroups.map(\.id), ["z"])
    }

    @MainActor
    func testLiveRunWinsOverRicherHistoryAndInvalidatesRunningDetail() throws {
        let old = run("a", "p", .running, message: "Cached")
        let done = run("a", "p", .succeeded)
        let store = BuildMonitorStore(previewBuilds: [old])
        store.projectHistories["p"] = [old]
        store.buildDetailsByRunID["a"] = BuildRunDetail(runID: "a", source: .appStoreConnect)
        store.reconcileCaches(with: [done])
        store.builds = [done]
        XCTAssertNil(store.buildDetail(for: "a"))
        XCTAssertEqual(store.latestRun(matching: "a", fallback: old), done)
        XCTAssertEqual(store.historyRuns(for: try XCTUnwrap(store.availableProjects.first)), [done])
        store.reconcileCaches(with: [])
        XCTAssertTrue(store.projectHistories.isEmpty)
    }

    func testMissingTerminalTimesNeverAccumulateElapsedTime() {
        XCTAssertNil(run("1", "a", .failed).duration())
        XCTAssertNil(BuildStepDetail(id: "s", number: 1, name: "CI", state: .canceled, startedAt: Date()).duration())
        XCTAssertNil(BuildActionDetail(id: "a", name: "CI", actionType: "Test", state: .succeeded, startedAt: Date()).duration())
    }

    func testPartialFailureRetainsOnlyFailedProjectsAndTheirOriginalTimestamp() throws {
        let old = Date(timeIntervalSince1970: 1)
        let now = Date(timeIntervalSince1970: 100)
        let scope = RefreshScope(MonitorPreferences(githubActionsRepos: ["a/atlas", "b/atlas"]), generation: 0)
        var poll = PollResult()
        let healthy = run("live", "gha:a/atlas", .running)
        let cached = run("cached", "gha:b/atlas", .failed)
        poll.batches[.githubActions] = ProviderBatch(
            runs: [healthy], failures: [cached.projectID: URLError(.timedOut)], successes: 1
        )
        poll.batches[.appStoreConnect] = ProviderBatch(successes: 1)
        let retained = poll.retained(from: [
            run("removed", "gha:c/atlas", .failed), run("empty", "asc", .failed), cached
        ], scope: scope)
        XCTAssertEqual(retained, [cached])
        let map = poll.freshness(for: retained, existing: [:], previous: old, checkedAt: now)
        XCTAssertEqual(map[cached.projectID]?.lastCheckedAt, old)
        XCTAssertEqual(map[cached.projectID]?.staleReason, .refreshFailed)
        XCTAssertEqual(map[healthy.projectID]?.lastCheckedAt, now)
        XCTAssertEqual(map.count, 2)
        XCTAssertTrue(poll.succeeded)
        XCTAssertNotNil(poll.message)
    }

    func testSourceFailureKeepsChecksButCannotRestoreUncheckedRepository() {
        let scope = RefreshScope(MonitorPreferences(githubActionsRepos: ["b/atlas"]), generation: 2)
        let checks = CloudBuildRun(id: "gh-1", projectID: "a/atlas", projectName: "Atlas",
                                   workflowName: "CI", state: .queued, createdAt: Date(), source: .githubChecks)
        let poll = PollResult(errors: [.githubChecks: URLError(.timedOut), .githubActions: URLError(.timedOut)])
        XCTAssertFalse(poll.succeeded)
        XCTAssertEqual(poll.retained(from: [checks, run("gha-1", "gha:a/atlas", .running)], scope: scope), [checks])
    }

    func testMixedBatchDistinguishesEmptyMissingAndFailedProjects() async throws {
        let batch = try await ProviderBatch.collect(["empty", "missing", "failed"], id: { $0 }) { id in
            if id == "failed" { throw URLError(.timedOut) }
            if id == "missing" { throw ProviderBatch.Disappeared() }
            return []
        }
        XCTAssertEqual(batch.successes, 1)
        XCTAssertEqual(Array(batch.failures.keys), ["failed"])
        XCTAssertTrue(try batch.values().isEmpty)
    }

    func testBranchRefEncodingAndFractionalTimestamp() {
        XCTAssertEqual(GitHubChecksProvider.encodedRef("fix/a+b&c"), "fix%2Fa%2Bb%26c")
        XCTAssertNotNil(GitHubChecksProvider.parseISO8601("2026-01-01T11:12:13.001Z"))
    }
}
