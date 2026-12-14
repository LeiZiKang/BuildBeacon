import XCTest
@testable import BuildBeaconCore

private struct EmptyKeychain: ASCCredentialStoring {
    func load() -> ASCCredentials? { nil }
    func save(_ credentials: ASCCredentials) -> Bool { false }
    func clear() {}
}

private struct LockedKeychain: ASCCredentialStoring {
    func load() -> ASCCredentials? {
        ASCCredentials(issuerID: "team", keyID: "key", privateKeyPEM: "PRIVATE KEY fixture")
    }
    func save(_ credentials: ASCCredentials) -> Bool { false }
    func clear() {}
}

final class RefreshLifecycleTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    @MainActor
    func testDisablingLastSourceClearsSnapshotSelectionAndOrphanedData() async throws {
        let bus = AgentEventBus(baseDirectory: directory)
        let run = SampleBuildFixtures.githubActionsDemoRun()
        let budget = SampleBuildFixtures.computeBudgetSnapshot(budgetHours: 25, resetDay: 1)
        try bus.writeSnapshot(builds: [run], computeBudget: budget)
        let store = BuildMonitorStore(keychain: EmptyKeychain(), eventBus: bus)
        store.preferences = MonitorPreferences(useAppStoreConnect: false, useGitHubFallback: false)
        store.toggleProjectFilter(run.projectID)
        store.projectHistories[run.projectID] = [run]
        store.detailErrors[run.id] = "Expired"
        await store.refresh()
        XCTAssertFalse(store.isRefreshing)
        XCTAssertFalse(store.isFilteringProjects)
        XCTAssertTrue(store.projectHistories.isEmpty)
        XCTAssertTrue(store.projectFreshness.isEmpty)
        XCTAssertTrue(store.detailErrors.isEmpty)
        XCTAssertNotNil(store.lastError)
        XCTAssertEqual(bus.readSnapshot()?.builds, [])
        XCTAssertEqual(bus.readSnapshot()?.computeBudget?.usedSeconds, budget.usedSeconds)
    }

    @MainActor
    func testHistoryAuthFailurePersistsWithoutErasingBudgetOrClaimingPollRecovery() throws {
        let bus = AgentEventBus(baseDirectory: directory)
        let run = SampleBuildFixtures.activeBoard()[0]
        let budget = SampleBuildFixtures.computeBudgetSnapshot(budgetHours: 25, resetDay: 1)
        try bus.writeSnapshot(builds: [run], computeBudget: budget)
        let store = BuildMonitorStore(keychain: EmptyKeychain(), eventBus: bus)
        store.recordHistoryFreshness(projectID: run.projectID, source: run.source, error: ASCClientError.httpError(401, "expired"))
        store.recordHistoryFreshness(projectID: run.projectID, source: run.source, error: nil)
        let snapshot = try XCTUnwrap(bus.readSnapshot())
        XCTAssertTrue(store.summary.hasAuthExpiration)
        XCTAssertEqual(snapshot.projectFreshness?[run.projectID]?.staleReason, .authExpired)
        XCTAssertEqual(snapshot.computeBudget?.usedSeconds, budget.usedSeconds)
    }

    @MainActor
    func testCalibrationWithEmptyCacheAndInvalidInput() throws {
        let bus = AgentEventBus(baseDirectory: directory)
        let name = "budget-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = BuildMonitorStore(keychain: EmptyKeychain(), eventBus: bus, defaults: defaults)
        for input in ["inf", "1e100", "5::22", "3:60", "NaN", "-2"] {
            XCTAssertNotNil(store.calibrateComputeBudget(realUsedInput: input))
        }
        XCTAssertNil(store.calibrateComputeBudget(realUsedInput: "1:10"))
        XCTAssertEqual(store.computeBudget?.usedSeconds, 4200)
        XCTAssertEqual(bus.readSnapshot()?.computeBudget?.usedSeconds, 4200)
        store.resetComputeCalibration()
        XCTAssertEqual(store.computeBudget?.usedSeconds, 0)
    }

    @MainActor
    func testRerunInvalidatesFailureCacheOnDiskAndInMemory() throws {
        let bus = AgentEventBus(baseDirectory: directory)
        let failed = try XCTUnwrap(SampleBuildFixtures.activeBoard().first { $0.state == .failed })
        try bus.writeSnapshot(builds: [failed])
        try bus.writeDiagnostics(SampleBuildFixtures.failureDiagnostics(for: failed))
        let store = BuildMonitorStore(keychain: EmptyKeychain(), eventBus: bus)
        let rerun = CloudBuildRun(id: failed.id, projectID: failed.projectID, projectName: failed.projectName,
                                  workflowName: failed.workflowName, state: .running, createdAt: Date(), source: failed.source)
        store.reconcileCaches(with: [rerun])
        XCTAssertNil(store.diagnostics(for: failed.id))
        XCTAssertNil(bus.readDiagnostics(forRunID: failed.id))
    }

    @MainActor
    func testPreviewDoesNotWritePreferencesOrDispatchHooks() async throws {
        let name = "preview-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let bus = AgentEventBus(baseDirectory: directory)
        let store = BuildMonitorStore(eventBus: bus, defaults: defaults, previewBuilds: [])
        store.savePreferences(MonitorPreferences(displayMode: .menuBarOnly))
        XCTAssertEqual(BuildMonitorStore.savedDisplayMode(defaults: defaults), .dockOnly)
        let summary = await store.sendTestAgentEvent()
        XCTAssertEqual(summary.eventsLogged, 0)
        XCTAssertTrue(bus.readEvents().isEmpty)
    }

    func testCancelledCommandDoesNotWaitForTimeout() async {
        let task = Task { try await ChildCommand.run("/bin/sleep", arguments: ["10"]) }
        await Task.yield()
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Cancellation should throw")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    func testDeadlineCoversPipesInheritedAfterParentExits() async {
        do {
            _ = try await ChildCommand.run("/bin/sh", arguments: ["-c", "sleep 2 & exit 0"], timeout: 0.15)
            XCTFail("Reading an inherited pipe should time out")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("timed out"))
        }
    }

    func testConcurrentWatchUpdatesAndCorruptFileRecovery() throws {
        let bus = AgentEventBus(baseDirectory: directory)
        DispatchQueue.concurrentPerform(iterations: 20) { index in
            _ = try? bus.addWatch(AgentWatchRule(id: "\(index)", agentLabel: "Test"))
        }
        XCTAssertEqual(try bus.readWatches().count, 20)
        try bus.removeWatches(ids: ["2", "4"])
        XCTAssertEqual(try bus.readWatches().count, 18)
        let invalid = Data("invalid".utf8)
        try invalid.write(to: bus.watchesFileURL)
        XCTAssertThrowsError(try bus.addWatch(AgentWatchRule(agentLabel: "Test")))
        XCTAssertEqual(try Data(contentsOf: bus.watchesFileURL), invalid)
    }

    func testOneShotMatchesOnlyFirstCompletionEvenWithExternalHooksDisabled() async throws {
        let bus = AgentEventBus(baseDirectory: directory)
        try bus.addWatch(AgentWatchRule(id: "once", agentLabel: "Agent"))
        let completions = SampleBuildFixtures.allClearBoard().prefix(2).map {
            BuildCompletionEvent(build: $0, previousState: .running)
        }
        let summary = await AgentHookDispatcher().dispatch(
            completions: completions, bus: bus, config: AgentHooksConfig(enabled: false)
        )
        XCTAssertEqual(summary.retiredWatchIDs, ["once"])
        XCTAssertTrue(bus.loadWatches().isEmpty)
        XCTAssertEqual(bus.readEvents().compactMap(\.matchedWatchID), ["once"])
    }

    @MainActor
    func testCredentialWriteFailuresPreserveConnectedStateAndCachedRows() {
        let bus = AgentEventBus(baseDirectory: directory)
        let keychain = LockedKeychain()
        let store = BuildMonitorStore(keychain: keychain, eventBus: bus)
        store.builds = SampleBuildFixtures.activeBoard()
        XCTAssertFalse(store.saveCredentials(keychain.load()!))
        XCTAssertFalse(store.clearCredentials())
        XCTAssertTrue(store.hasASCCredentials)
        XCTAssertFalse(store.builds.isEmpty)
        XCTAssertEqual(store.ascCredentialGeneration, 0)
    }

    func testUnknownASCOutcomeDoesNotEmitSuccess() {
        let data = Data(#"{"data":[{"id":"1","attributes":{"executionProgress":"COMPLETE","completionStatus":"UNKNOWN"}}]}"#.utf8)
        XCTAssertThrowsError(try ASCClient.decodeBuildRuns(from: data, product: ASCProduct(id: "p", name: "Atlas")))
    }

    func testEmptyFailureDetailsDoNotClaimACleanBuild() {
        let detail = BuildRunDetail(runID: "1", source: .githubChecks)
        XCTAssertEqual(detail.diagnosticStatus(for: .failed), "Failed")
        XCTAssertEqual(detail.diagnosticStatus(for: .canceled), "Canceled")
        XCTAssertEqual(detail.diagnosticStatus(for: .succeeded), "Clean")
    }
}
