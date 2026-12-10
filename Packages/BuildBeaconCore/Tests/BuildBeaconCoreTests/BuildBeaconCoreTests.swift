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

    func testAgentWatchMatchingAndEventBusRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appending(path: "buildbeacon-test-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let bus = AgentEventBus(baseDirectory: tempDir)
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let run = SampleBuildFixtures.activeBoard(now: now)[0] // Kestrel Notes, main, a91f4c2e

        try bus.writeSnapshot(builds: [run], updatedAt: now)
        let loaded = try XCTUnwrap(bus.readSnapshot())
        XCTAssertEqual(loaded.runningCount, 1)
        XCTAssertEqual(loaded.builds.first?.projectName, "Kestrel Notes")

        let matchingRule = AgentWatchRule(
            id: "w-1",
            agentLabel: "Agent A",
            project: "kestrel",
            branch: "main",
            commitPrefix: "a91f4c2"
        )
        let nonMatchingRule = AgentWatchRule(
            id: "w-2",
            agentLabel: "Agent B",
            project: "Pebble Timer",
            branch: "main",
            commitPrefix: "a91f4c2"
        )
        XCTAssertTrue(matchingRule.matches(run))
        XCTAssertFalse(nonMatchingRule.matches(run))

        try bus.addWatch(matchingRule)
        try bus.addWatch(nonMatchingRule)
        XCTAssertEqual(bus.loadWatches().count, 2)
    }

    func testAgentHookDispatcherLogsEventRunsOptInShellHookAndRetiresOneShotWatch() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appending(path: "buildbeacon-dispatch-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let bus = AgentEventBus(baseDirectory: tempDir)
        let markerFile = tempDir.appending(path: "hook-output.txt")

        let oneShot = AgentWatchRule(
            id: "watch-oneshot",
            agentLabel: "Auth Feature Agent",
            project: "Kestrel Notes",
            branch: "main",
            commitPrefix: "a91f4c2",
            shellCommand: "printf '%s|%s|%s' \"$BUILDBEACON_PROJECT\" \"$BUILDBEACON_STATE\" \"$BUILDBEACON_AGENT\" > \"\(markerFile.path)\"",
            oneShot: true
        )
        let persistent = AgentWatchRule(
            id: "watch-persistent",
            agentLabel: "Release Monitor",
            project: "Kestrel Notes",
            oneShot: false
        )
        try bus.saveWatches([oneShot, persistent])

        let now = Date()
        let finishedBuild = CloudBuildRun(
            id: "run-kestrel-42",
            projectID: "proj-kestrel",
            projectName: "Kestrel Notes",
            workflowName: "Archive - iOS & TestFlight",
            buildNumber: 42,
            state: .succeeded,
            branch: "main",
            commitSHA: "a91f4c2e",
            startedAt: now.addingTimeInterval(-120),
            finishedAt: now,
            createdAt: now.addingTimeInterval(-130),
            source: .appStoreConnect
        )

        let dispatcher = AgentHookDispatcher()
        let summary = await dispatcher.dispatch(
            completions: [BuildCompletionEvent(build: finishedBuild, previousState: .running)],
            bus: bus,
            config: AgentHooksConfig(enabled: true, allowShellHooks: true),
            now: now
        )

        XCTAssertEqual(summary.eventsLogged, 1)
        XCTAssertEqual(summary.shellHooksRun, 1)
        XCTAssertEqual(summary.retiredWatchIDs, ["watch-oneshot"])

        // One-shot watch retired; persistent watch remains.
        let remaining = bus.loadWatches()
        XCTAssertEqual(remaining.map(\.id), ["watch-persistent"])

        // Events JSONL contains the completion event.
        let events = bus.readEvents()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].build.state, .succeeded)

        // Shell hook received exact environment variables.
        let hookText = try String(contentsOf: markerFile, encoding: .utf8)
        XCTAssertEqual(hookText, "Kestrel Notes|succeeded|Auth Feature Agent")
    }

    @MainActor
    func testMonitorStoreRestoresPreviousSnapshotAcrossRestart() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appending(path: "buildbeacon-restore-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let bus = AgentEventBus(baseDirectory: tempDir)
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        try bus.writeSnapshot(builds: SampleBuildFixtures.activeBoard(now: now), updatedAt: now)

        let restored = BuildMonitorStore(eventBus: bus)
        XCTAssertEqual(restored.summary.activeCount, 3)
        XCTAssertEqual(restored.lastUpdated, now)
    }

    func testAppDisplayModeCapabilitiesAndPreferencesBackwardCompatibility() throws {
        XCTAssertTrue(AppDisplayMode.dockAndMenuBar.showsDockIcon)
        XCTAssertTrue(AppDisplayMode.dockAndMenuBar.showsMenuBarItem)
        XCTAssertTrue(AppDisplayMode.dockAndMenuBar.opensMainWindowOnLaunch)

        XCTAssertTrue(AppDisplayMode.dockOnly.showsDockIcon)
        XCTAssertFalse(AppDisplayMode.dockOnly.showsMenuBarItem)
        XCTAssertTrue(AppDisplayMode.dockOnly.opensMainWindowOnLaunch)

        XCTAssertFalse(AppDisplayMode.menuBarOnly.showsDockIcon)
        XCTAssertTrue(AppDisplayMode.menuBarOnly.showsMenuBarItem)
        XCTAssertFalse(AppDisplayMode.menuBarOnly.opensMainWindowOnLaunch)

        // Legacy saved preferences JSON without displayMode must default safely.
        let legacyJSON = """
        {
          "useAppStoreConnect": true,
          "useGitHubFallback": false,
          "activePollSeconds": 20,
          "idlePollSeconds": 90,
          "notifyOnCompletion": true,
          "githubRepoLimit": 10
        }
        """
        // Fresh preferences and legacy JSON without displayMode default to Dock Only.
        XCTAssertEqual(MonitorPreferences().displayMode, .dockOnly)
        let decodedLegacy = try JSONDecoder().decode(MonitorPreferences.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decodedLegacy.displayMode, .dockOnly)
        XCTAssertEqual(decodedLegacy.activePollSeconds, 20)

        // Round-trip dockOnly preference.
        var prefs = MonitorPreferences(displayMode: .dockOnly)
        let encoded = try JSONEncoder().encode(prefs)
        let decoded = try JSONDecoder().decode(MonitorPreferences.self, from: encoded)
        XCTAssertEqual(decoded.displayMode, .dockOnly)

        prefs.displayMode = .menuBarOnly
        let encodedMenuOnly = try JSONEncoder().encode(prefs)
        let decodedMenuOnly = try JSONDecoder().decode(MonitorPreferences.self, from: encodedMenuOnly)
        XCTAssertEqual(decodedMenuOnly.displayMode, .menuBarOnly)
    }

    @MainActor
    func testSearchQueryFiltersProjectBlocksByProjectWorkflowBranchAndAgent() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let store = BuildMonitorStore.previewActive(now: now)
        XCTAssertEqual(store.totalProjectCount, 5)

        store.searchQuery = "kestrel"
        XCTAssertTrue(store.isSearching)
        XCTAssertEqual(store.projectGroups.map(\.projectName), ["Kestrel Notes"])

        store.searchQuery = "watchos"
        XCTAssertEqual(store.projectGroups.map(\.projectName), ["Pebble Timer"])

        store.searchQuery = "feat/raw-lut"
        XCTAssertEqual(store.projectGroups.map(\.projectName), ["Loom Camera"])

        store.searchQuery = "Markdown Sync"
        XCTAssertEqual(store.projectGroups.map(\.projectName), ["Kestrel Notes"])

        store.searchQuery = "nonexistent-project-xyz"
        XCTAssertTrue(store.projectGroups.isEmpty)
    }

    func testASCAppIconURLDecodingSubstitutesDimensionsAndFormat() {
        let json = """
        {
          "data": [
            {
              "attributes": {
                "iconAssetToken": {
                  "templateUrl": "https://is1-ssl.mzstatic.com/image/thumb/Purple/v4/demo/{w}x{h}bb.{f}"
                }
              }
            }
          ]
        }
        """
        let url = ASCClient.decodeAppIconURL(from: Data(json.utf8), size: 128)
        XCTAssertEqual(
            url?.absoluteString,
            "https://is1-ssl.mzstatic.com/image/thumb/Purple/v4/demo/128x128bb.png"
        )
    }

    func testBuildStartTimeAndDurationFormatting() throws {
        let iso = ISO8601DateFormatter()
        let created = try XCTUnwrap(iso.date(from: "2026-12-10T11:34:00Z"))
        let started = try XCTUnwrap(iso.date(from: "2026-12-10T11:35:00Z"))
        let finished = try XCTUnwrap(iso.date(from: "2026-12-10T11:39:12Z"))
        let shanghai = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))

        let completed = CloudBuildRun(
            id: "run-1",
            projectID: "p1",
            projectName: "Kestrel Notes",
            workflowName: "Archive - iOS",
            state: .succeeded,
            startedAt: started,
            finishedAt: finished,
            createdAt: created,
            source: .appStoreConnect
        )
        XCTAssertEqual(completed.effectiveStartDate, started)
        XCTAssertEqual(completed.formattedStartTime(timeZone: shanghai), "Dec 10, 2026, 19:35")
        XCTAssertEqual(completed.formattedDuration(), "4m 12s")

        let queued = CloudBuildRun(
            id: "run-2",
            projectID: "p1",
            projectName: "Kestrel Notes",
            workflowName: "Nightly Beta",
            state: .queued,
            startedAt: nil,
            finishedAt: nil,
            createdAt: created,
            source: .appStoreConnect
        )
        XCTAssertEqual(queued.effectiveStartDate, created)
        XCTAssertEqual(queued.formattedStartTime(timeZone: shanghai), "Dec 10, 2026, 19:34")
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
