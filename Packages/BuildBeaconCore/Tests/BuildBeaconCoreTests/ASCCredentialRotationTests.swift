import CryptoKit
import Foundation
import Synchronization
import XCTest
@testable import BuildBeaconCore

private actor AsyncSignal {
    private var signaled = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func signal() {
        signaled = true
        let pending = waiters
        waiters.removeAll()
        pending.forEach { $0.resume() }
    }

    func wait() async {
        if signaled { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }
}

private final class InMemoryCredentialStore: ASCCredentialStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var current: ASCCredentials?

    init(_ initial: ASCCredentials? = nil) {
        self.current = initial
    }

    func load() -> ASCCredentials? {
        lock.withLock { current }
    }

    @discardableResult
    func save(_ credentials: ASCCredentials) -> Bool {
        lock.withLock {
            current = credentials
            return true
        }
    }

    func clear() {
        lock.withLock {
            current = nil
        }
    }
}

private final class RotationMockURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.withLock { handler = newHandler }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let current = Self.lock.withLock { Self.handler }
        guard let current else {
            client?.urlProtocol(self, didFailWithError: URLError(.cancelled))
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let (response, data) = try current(self.request)
                self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                self.client?.urlProtocol(self, didLoad: data)
                self.client?.urlProtocolDidFinishLoading(self)
            } catch {
                self.client?.urlProtocol(self, didFailWithError: error)
            }
        }
    }

    override func stopLoading() {}
}

final class ASCCredentialRotationTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("buildbeacon-rotation-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        RotationMockURLProtocol.setHandler(nil)
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    private func makeCredentials(keyID: String) -> ASCCredentials {
        let key = P256.Signing.PrivateKey()
        return ASCCredentials(
            issuerID: "11111111-2222-3333-4444-555555555555",
            keyID: keyID,
            privateKeyPEM: key.pemRepresentation
        )
    }

    private func makeSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        RotationMockURLProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [RotationMockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private static func httpResponse(url: URL, statusCode: Int) -> HTTPURLResponse {
        HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: "HTTP/1.1", headerFields: nil)!
    }

    private static func keyID(from request: URLRequest) -> String? {
        guard let auth = request.value(forHTTPHeaderField: "Authorization"),
              auth.hasPrefix("Bearer ") else { return nil }
        let token = String(auth.dropFirst("Bearer ".count))
        let parts = token.split(separator: ".")
        guard let headerPart = parts.first else { return nil }
        var base64 = String(headerPart)
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64.append("=") }
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json["kid"] as? String
    }

    @MainActor
    func testLate401HistoryResponseAfterKeyRotationAndGoodPollDoesNotFlipBackToStale() async throws {
        let oldKey = makeCredentials(keyID: "OLDKEY0001")
        let newKey = makeCredentials(keyID: "NEWKEY0002")

        let oldHistoryStarted = AsyncSignal()
        let releaseOld401 = DispatchSemaphore(value: 0)

        let session = makeSession { request in
            let url = try XCTUnwrap(request.url)
            let kid = Self.keyID(from: request)

            if kid == "OLDKEY0001" {
                Task { await oldHistoryStarted.signal() }
                _ = releaseOld401.wait(timeout: .now() + 5)
                let body = #"{"errors":[{"status":"401","title":"Unauthorized"}]}"#
                return (Self.httpResponse(url: url, statusCode: 401), Data(body.utf8))
            }

            if url.path == "/v1/ciProducts" {
                let json = #"{"data":[{"id":"prod-alpha","attributes":{"name":"AlphaApp"}}]}"#
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))
            }

            if url.path == "/v1/ciProducts/prod-alpha/buildRuns" {
                let json = """
                {
                  "data": [
                    {
                      "id": "run-good-1",
                      "attributes": {
                        "number": 88,
                        "createdDate": "2026-12-11T10:00:00Z",
                        "executionProgress": "COMPLETE",
                        "completionStatus": "SUCCEEDED"
                      }
                    }
                  ],
                  "included": []
                }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))
            }

            return (Self.httpResponse(url: url, statusCode: 404), Data())
        }

        let suiteName = "buildbeacon.rotation.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = BuildMonitorStore(
            keychain: InMemoryCredentialStore(oldKey),
            ascClient: ASCClient(session: session),
            eventBus: AgentEventBus(baseDirectory: tempDir),
            defaults: defaults
        )
        var prefs = MonitorPreferences()
        prefs.useAppStoreConnect = true
        prefs.useGitHubFallback = false
        prefs.useGitHubActions = false
        store.savePreferences(prefs)

        let seedRun = CloudBuildRun(
            id: "run-seed",
            projectID: "prod-alpha",
            projectName: "AlphaApp",
            workflowName: "Release",
            buildNumber: 87,
            state: .succeeded,
            branch: "main",
            commitSHA: "abc1234",
            createdAt: Date().addingTimeInterval(-300),
            source: .appStoreConnect
        )
        store.builds = [seedRun]
        let group = try XCTUnwrap(ProjectBuildGroup.group([seedRun]).first)

        // 1. Start a history request with the old key and wait until it is in flight.
        let lateHistoryTask = Task {
            await store.loadHistory(for: group, force: true)
        }
        await oldHistoryStarted.wait()

        // 2. Rotate the key and complete a healthy poll with the new key.
        XCTAssertTrue(store.saveCredentials(newKey))
        await store.refresh()

        XCTAssertNil(store.freshness(for: "prod-alpha")?.staleReason)
        XCTAssertFalse(store.summary.hasAuthExpiration)

        // 3. Now let the stale 401 from the old key arrive after the good poll.
        releaseOld401.signal()
        await lateHistoryTask.value

        // 4. The late 401 must NOT flip the app back to amber / authExpired.
        XCTAssertNil(store.freshness(for: "prod-alpha")?.staleReason)
        XCTAssertFalse(store.summary.hasAuthExpiration)
        XCTAssertNil(store.historyErrors["prod-alpha"])
    }

    @MainActor
    func testInFlightRefresh401SupersededByKeyRotationDoesNotMarkStale() async throws {
        let oldKey = makeCredentials(keyID: "OLDKEY0003")
        let newKey = makeCredentials(keyID: "NEWKEY0004")

        let oldRefreshStarted = AsyncSignal()
        let releaseOldRefresh = DispatchSemaphore(value: 0)

        let session = makeSession { request in
            let url = try XCTUnwrap(request.url)
            let kid = Self.keyID(from: request)

            if kid == "OLDKEY0003" {
                Task { await oldRefreshStarted.signal() }
                _ = releaseOldRefresh.wait(timeout: .now() + 5)
                let body = #"{"errors":[{"status":"401","title":"Unauthorized"}]}"#
                return (Self.httpResponse(url: url, statusCode: 401), Data(body.utf8))
            }

            if url.path == "/v1/ciProducts" {
                let json = #"{"data":[{"id":"prod-beta","attributes":{"name":"BetaApp"}}]}"#
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))
            }

            if url.path == "/v1/ciProducts/prod-beta/buildRuns" {
                let json = """
                {
                  "data": [
                    {
                      "id": "run-beta-1",
                      "attributes": {
                        "number": 12,
                        "createdDate": "2026-12-11T10:00:00Z",
                        "executionProgress": "COMPLETE",
                        "completionStatus": "SUCCEEDED"
                      }
                    }
                  ],
                  "included": []
                }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))
            }

            return (Self.httpResponse(url: url, statusCode: 404), Data())
        }

        let suiteName = "buildbeacon.rotation.refresh.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = BuildMonitorStore(
            keychain: InMemoryCredentialStore(oldKey),
            ascClient: ASCClient(session: session),
            eventBus: AgentEventBus(baseDirectory: tempDir),
            defaults: defaults
        )
        var prefs = MonitorPreferences()
        prefs.useAppStoreConnect = true
        prefs.useGitHubFallback = false
        prefs.useGitHubActions = false
        store.savePreferences(prefs)

        let seedRun = CloudBuildRun(
            id: "run-beta-0",
            projectID: "prod-beta",
            projectName: "BetaApp",
            workflowName: "CI",
            buildNumber: 11,
            state: .succeeded,
            branch: "main",
            commitSHA: "def5678",
            createdAt: Date().addingTimeInterval(-300),
            source: .appStoreConnect
        )
        store.builds = [seedRun]
        store.projectFreshness = FreshnessTracker.applyingFreshRuns([seedRun], checkedAt: Date(), existing: [:])

        let refreshTask = Task {
            await store.refresh()
        }
        await oldRefreshStarted.wait()

        // Rotate while the old refresh is still in flight, then let the old 401 resolve.
        XCTAssertTrue(store.saveCredentials(newKey))
        releaseOldRefresh.signal()
        await refreshTask.value

        // Even immediately after the superseded refresh exits, the old 401 must not mark stale.
        XCTAssertNil(store.freshness(for: "prod-beta")?.staleReason)
        XCTAssertFalse(store.summary.hasAuthExpiration)
    }

    @MainActor
    func testClearingCredentialsDuringDiscoveryDiscardsLateProductsAndUsage() async throws {
        let credentials = makeCredentials(keyID: "OLDKEY0004")
        let started = AsyncSignal()
        let release = DispatchSemaphore(value: 0)
        let session = makeSession { request in
            Task { await started.signal() }
            _ = release.wait(timeout: .now() + 5)
            let json = #"{"data":[{"id":"old","attributes":{"name":"Old"}}]}"#
            return (Self.httpResponse(url: try XCTUnwrap(request.url), statusCode: 200), Data(json.utf8))
        }
        let name = "rotation-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let bus = AgentEventBus(baseDirectory: tempDir)
        let store = BuildMonitorStore(keychain: InMemoryCredentialStore(credentials),
                                      ascClient: ASCClient(session: session), eventBus: bus, defaults: defaults)
        store.builds = SampleBuildFixtures.activeBoard() + [SampleBuildFixtures.githubActionsDemoRun()]
        store.computeBudget = SampleBuildFixtures.computeBudgetSnapshot(budgetHours: 25, resetDay: 1)
        let task = Task { await store.loadASCProducts() }
        await started.wait()
        XCTAssertTrue(store.clearCredentials())
        release.signal()
        await task.value
        XCTAssertFalse(store.isLoadingASCProducts)
        XCTAssertTrue(store.ascProducts.isEmpty)
        XCTAssertNil(store.computeBudget)
        XCTAssertNil(bus.readSnapshot()?.computeBudget)
        XCTAssertEqual(store.builds.map(\.source), [.githubChecks, .githubActions])
        XCTAssertEqual(bus.readSnapshot()?.builds.map(\.source), [.githubChecks, .githubActions])
    }

    @MainActor
    func testConcurrentRequestsCoalesceToOneFollowUpWithoutPublishingRemovedRows() async {
        let count = Mutex(0)
        let started = AsyncSignal()
        let release = DispatchSemaphore(value: 0)
        let session = makeSession { request in
            let number = count.withLock { value in value += 1; return value }
            if number == 1 {
                Task { await started.signal() }
                _ = release.wait(timeout: .now() + 5)
            }
            return (Self.httpResponse(url: try XCTUnwrap(request.url), statusCode: 200), Data(#"{"data":[]}"#.utf8))
        }
        let store = BuildMonitorStore(
            keychain: InMemoryCredentialStore(makeCredentials(keyID: "POLLTEST")),
            ascClient: ASCClient(session: session), eventBus: AgentEventBus(baseDirectory: tempDir)
        )
        store.preferences = MonitorPreferences(useGitHubFallback: false, showComputeBudget: false)
        store.builds = SampleBuildFixtures.activeBoard()
        let first = Task { await store.refresh() }
        await started.wait()
        for _ in 0..<4 { await store.refresh() }
        release.signal()
        await first.value
        XCTAssertFalse(store.isRefreshing)
        XCTAssertTrue(store.builds.isEmpty)
        XCTAssertEqual(count.withLock { $0 }, 2)
        XCTAssertEqual(store.eventBus.readSnapshot()?.builds, [])
    }
}
