import CryptoKit
import Foundation
import XCTest
@testable import BuildBeaconCore

final class ASCClientResilienceTests: XCTestCase {
    private func makeTestCredentials() -> ASCCredentials {
        let key = P256.Signing.PrivateKey()
        return ASCCredentials(
            issuerID: "11111111-2222-3333-4444-555555555555",
            keyID: "TESTKEY123",
            privateKeyPEM: key.pemRepresentation
        )
    }

    private func makeMockSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        MockASCURLProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockASCURLProtocol.self]
        return URLSession(configuration: config)
    }

    override func tearDown() {
        MockASCURLProtocol.setHandler(nil)
        super.tearDown()
    }

    func testFetchAllBuildRunsSkipsOrphaned404ProductAndKeepsHealthyProducts() async throws {
        let session = makeMockSession { request in
            let url = try XCTUnwrap(request.url)
            let path = url.path

            if path == "/v1/ciProducts" {
                let json = """
                {
                  "data": [
                    { "id": "prod-healthy", "attributes": { "name": "HealthyApp" } },
                    { "id": "prod-stale", "attributes": { "name": "StaleApp" } }
                  ]
                }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))
            }

            if path == "/v1/ciProducts/prod-stale/buildRuns" {
                let json = """
                { "errors": [{ "status": "404", "code": "NOT_FOUND", "title": "Not Found" }] }
                """
                return (Self.httpResponse(url: url, statusCode: 404), Data(json.utf8))
            }

            if path == "/v1/ciProducts/prod-healthy/buildRuns" {
                let json = """
                {
                  "data": [
                    {
                      "id": "run-ok-1",
                      "attributes": {
                        "number": 42,
                        "createdDate": "2026-12-10T10:00:00Z",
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

        let client = ASCClient(session: session)
        let runs = try await client.fetchAllBuildRuns(credentials: makeTestCredentials())

        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].projectName, "HealthyApp")
        XCTAssertEqual(runs[0].buildNumber, 42)
        XCTAssertEqual(runs[0].state, .succeeded)
        XCTAssertEqual(runs[0].source, .appStoreConnect)
    }

    func testFetchAllBuildRunsThrowsWhenEveryProductFailsWithNon404Error() async {
        let session = makeMockSession { request in
            let url = try XCTUnwrap(request.url)
            if url.path == "/v1/ciProducts" {
                let json = """
                { "data": [{ "id": "prod-1", "attributes": { "name": "DemoApp" } }] }
                """
                return (Self.httpResponse(url: url, statusCode: 200), Data(json.utf8))
            }
            return (Self.httpResponse(url: url, statusCode: 500), Data("server error".utf8))
        }

        let client = ASCClient(session: session)
        do {
            _ = try await client.fetchAllBuildRuns(credentials: makeTestCredentials())
            XCTFail("Expected ASCClientError.httpError(500, ...)")
        } catch let ASCClientError.httpError(code, _) {
            XCTAssertEqual(code, 500)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    private static func httpResponse(url: URL, statusCode: Int) -> HTTPURLResponse {
        HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
    }
}

private final class LockedHandlerBox: @unchecked Sendable {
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

private final class MockASCURLProtocol: URLProtocol, @unchecked Sendable {
    private static let box = LockedHandlerBox()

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
