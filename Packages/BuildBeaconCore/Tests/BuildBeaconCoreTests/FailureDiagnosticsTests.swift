import CryptoKit
import Foundation
import XCTest
@testable import BuildBeaconCore

final class FailureDiagnosticsTests: XCTestCase {
    private func makeTestCredentials() -> ASCCredentials {
        let key = P256.Signing.PrivateKey()
        return ASCCredentials(
            issuerID: "11111111-2222-3333-4444-555555555555",
            keyID: "DIAGKEY123",
            privateKeyPEM: key.pemRepresentation
        )
    }

    private func makeMockSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        MockDiagnosticsURLProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockDiagnosticsURLProtocol.self]
        return URLSession(configuration: config)
    }

    override func tearDown() {
        MockDiagnosticsURLProtocol.setHandler(nil)
        super.tearDown()
    }

    func testASCFetchFailureDiagnosticsCollectsIssuesAndTestFailures() async throws {
        let session = makeMockSession { request in
            let url = try XCTUnwrap(request.url)
            switch url.path {
            case "/v1/ciBuildRuns/run-fail-1/actions":
                let json = """
                {
                  "data": [
                    {
                      "id": "act-archive",
                      "attributes": {
                        "name": "Archive - iOS",
                        "actionType": "ARCHIVE",
                        "executionProgress": "COMPLETE",
                        "completionStatus": "FAILED",
                        "issueCounts": { "errors": 2, "warnings": 1, "testFailures": 0, "analyzerWarnings": 0 }
                      }
                    },
                    {
                      "id": "act-test",
                      "attributes": {
                        "name": "Test - iOS",
                        "actionType": "TEST",
                        "executionProgress": "COMPLETE",
                        "completionStatus": "FAILED",
                        "issueCounts": { "errors": 0, "warnings": 0, "testFailures": 1, "analyzerWarnings": 0 }
                      }
                    },
                    {
                      "id": "act-ok",
                      "attributes": {
                        "name": "Analyze",
                        "actionType": "ANALYZE",
                        "executionProgress": "COMPLETE",
                        "completionStatus": "SUCCEEDED",
                        "issueCounts": { "errors": 0, "warnings": 0, "testFailures": 0, "analyzerWarnings": 0 }
                      }
                    }
                  ]
                }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))

            case "/v1/ciBuildActions/act-archive/issues":
                let json = """
                {
                  "data": [
                    {
                      "id": "iss-warn",
                      "attributes": {
                        "issueType": "WARNING",
                        "message": "Immutable value 'temp' was never used",
                        "fileSource": { "path": "Sources/Foo.swift", "lineNumber": 12 }
                      }
                    },
                    {
                      "id": "iss-err-1",
                      "attributes": {
                        "issueType": "ERROR",
                        "message": "Cannot find 'MTLCompileOptions' in scope",
                        "fileSource": { "path": "Sources/Metal/LUTPipeline.swift", "lineNumber": 142 }
                      }
                    },
                    {
                      "id": "iss-err-dup",
                      "attributes": {
                        "issueType": "ERROR",
                        "message": "Cannot find 'MTLCompileOptions' in scope",
                        "fileSource": { "path": "Sources/Metal/LUTPipeline.swift", "lineNumber": 142 }
                      }
                    }
                  ]
                }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))

            case "/v1/ciBuildActions/act-test/issues":
                return (Self.httpResponse(url: url, statusCode: 200), Data(#"{"data":[]}"#.utf8))

            case "/v1/ciBuildActions/act-test/testResults":
                let json = """
                {
                  "data": [
                    {
                      "id": "tr-pass",
                      "attributes": {
                        "className": "LUTPipelineTests",
                        "name": "testSuccessPath",
                        "status": "SUCCESS"
                      }
                    },
                    {
                      "id": "tr-fail",
                      "attributes": {
                        "className": "LUTPipelineTests",
                        "name": "testRawToneMapping",
                        "status": "FAILURE",
                        "message": "XCTAssertEqual failed: (0.42) is not equal to (0.50)",
                        "fileSource": { "path": "Tests/LUTPipelineTests.swift", "lineNumber": 64 }
                      }
                    }
                  ]
                }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))

            default:
                return (Self.httpResponse(url: url, statusCode: 404), Data())
            }
        }

        let run = CloudBuildRun(
            id: "run-fail-1",
            projectID: "prod-1",
            projectName: "Loom Camera",
            workflowName: "Release Candidate",
            buildNumber: 15,
            state: .failed,
            branch: "feat/raw-lut",
            commitSHA: "7e02b5a9",
            createdAt: Date(),
            webURL: URL(string: "https://appstoreconnect.apple.com"),
            source: .appStoreConnect
        )

        let client = ASCClient(session: session)
        let diagnostics = try await client.fetchFailureDiagnostics(credentials: makeTestCredentials(), for: run)

        XCTAssertEqual(diagnostics.actions.count, 3)
        XCTAssertEqual(diagnostics.failedActions.count, 2)
        XCTAssertEqual(diagnostics.errorIssues.count, 1) // deduped identical compiler error
        XCTAssertEqual(diagnostics.warningIssues.count, 1)
        XCTAssertEqual(diagnostics.issues.first?.issueType, .error) // errors sorted before warnings
        XCTAssertEqual(diagnostics.testFailures.count, 1)
        XCTAssertEqual(diagnostics.testFailures[0].qualifiedName, "LUTPipelineTests.testRawToneMapping")
        XCTAssertEqual(
            diagnostics.oneLineSummary,
            "LUTPipeline.swift:142 — Cannot find 'MTLCompileOptions' in scope"
        )
        XCTAssertTrue(diagnostics.formattedReport.contains("Sources/Metal/LUTPipeline.swift:142"))
        XCTAssertTrue(diagnostics.formattedReport.contains("LUTPipelineTests.testRawToneMapping"))
    }

    func testGitHubCheckRunExtractsFailureSummaryAndDiagnostics() throws {
        let checkRunsJSON = """
        {
          "check_runs": [
            {
              "id": 998877,
              "name": "Xcode Cloud - iOS Release",
              "head_sha": "abc1234def",
              "status": "completed",
              "conclusion": "failure",
              "started_at": "2026-12-11T10:00:00Z",
              "completed_at": "2026-12-11T10:04:00Z",
              "details_url": "https://appstoreconnect.apple.com/teams/1/apps/2/ci/builds/99",
              "app": { "slug": "xcode-cloud" },
              "output": {
                "title": "Build failed with 2 errors",
                "summary": "Archive action failed on scheme DemoApp",
                "text": "Missing signing profile for bundle id com.example.demo"
              }
            }
          ]
        }
        """

        let runs = try GitHubChecksProvider.decodeCheckRuns(
            from: Data(checkRunsJSON.utf8),
            repoName: "DemoApp",
            repoID: "demo/DemoApp",
            branch: "main"
        )
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].state, .failed)
        XCTAssertEqual(runs[0].failureSummary, "Build failed with 2 errors")

        let singleRunJSON = """
        {
          "id": 998877,
          "name": "Xcode Cloud - iOS Release",
          "head_sha": "abc1234def",
          "status": "completed",
          "conclusion": "failure",
          "details_url": "https://appstoreconnect.apple.com/teams/1/apps/2/ci/builds/99",
          "output": {
            "title": "Build failed with 2 errors",
            "summary": "Archive action failed on scheme DemoApp",
            "text": "Missing signing profile for bundle id com.example.demo"
          }
        }
        """
        let diag = try GitHubChecksProvider.decodeCheckRunDiagnostics(
            from: Data(singleRunJSON.utf8),
            run: runs[0]
        )
        XCTAssertEqual(diag.source, .githubChecks)
        XCTAssertTrue(diag.rawSummary?.contains("Missing signing profile") == true)
        XCTAssertTrue(diag.formattedReport.contains("Archive action failed on scheme DemoApp"))
    }

    func testEventBusCachesAndAttachesDiagnosticsToFailedAgentEvents() async throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appending(path: "buildbeacon-diag-test-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let bus = AgentEventBus(baseDirectory: tmpDir)
        let fixedDate = Date(timeIntervalSince1970: 1_765_000_000)
        let failedRun = CloudBuildRun(
            id: "../weird/run:42",
            projectID: "proj-1",
            projectName: "Kestrel Notes",
            workflowName: "Archive - iOS",
            buildNumber: 42,
            state: .failed,
            branch: "main",
            commitSHA: "deadbeef",
            createdAt: fixedDate,
            source: .appStoreConnect
        )
        let diag = BuildFailureDiagnostics(
            runID: failedRun.id,
            projectName: failedRun.projectName,
            workflowName: failedRun.workflowName,
            buildNumber: 42,
            branch: "main",
            commitSHA: "deadbeef",
            fetchedAt: fixedDate,
            source: .appStoreConnect,
            issues: [
                BuildIssueDiagnostic(
                    id: "i-1",
                    actionName: "Archive - iOS",
                    issueType: .error,
                    message: "Undefined symbol: _foo",
                    filePath: "Sources/Main.swift",
                    lineNumber: 10
                )
            ]
        )

        try bus.writeDiagnostics(diag)
        // Verify sanitized filename stays inside diagnostics/ directory
        XCTAssertEqual(
            bus.diagnosticsFileURL(forRunID: failedRun.id).deletingLastPathComponent().standardizedFileURL,
            bus.diagnosticsDirectoryURL.standardizedFileURL
        )

        let loaded = bus.readDiagnostics(forRunID: failedRun.id)
        XCTAssertEqual(loaded, diag)

        let dispatcher = AgentHookDispatcher()
        let summary = await dispatcher.dispatch(
            completions: [BuildCompletionEvent(build: failedRun, previousState: .running)],
            bus: bus,
            config: AgentHooksConfig(enabled: true)
        )
        XCTAssertEqual(summary.eventsLogged, 1)

        let events = bus.readEvents()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].diagnostics, diag)
    }

    private static func httpResponse(url: URL, statusCode: Int) -> HTTPURLResponse {
        HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
    }
}

private final class LockedDiagHandlerBox: @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    func set(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    func get() -> (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))? {
        lock.lock()
        defer { lock.unlock() }
        return handler
    }
}

private final class MockDiagnosticsURLProtocol: URLProtocol, @unchecked Sendable {
    private static let box = LockedDiagHandlerBox()

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        box.set(newHandler)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.box.get() else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
