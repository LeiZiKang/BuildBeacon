import Foundation

public enum ASCClientError: Error, LocalizedError {
    case httpError(Int, String)
    case decodingFailed(String)

    public var errorDescription: String? {
        switch self {
        case .httpError(let code, let detail):
            return "App Store Connect HTTP \(code): \(detail)"
        case .decodingFailed(let detail):
            return "Failed to parse App Store Connect response: \(detail)"
        }
    }
}

/// Official App Store Connect REST API client for discovering all Xcode Cloud products and their build runs.
public final class ASCClient: Sendable {
    private let session: URLSession
    private let baseURL = URL(string: "https://api.appstoreconnect.apple.com/v1")!

    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// Fetches all Xcode Cloud products visible to the API key and their latest build runs concurrently.
    /// Per-product 404 responses (orphaned or deleted Xcode Cloud products still returned by `/v1/ciProducts`)
    /// are skipped so one stale product never hides healthy projects.
    public func fetchAllBuildRuns(
        credentials: ASCCredentials,
        runsPerProduct: Int = 5,
        now: Date = Date()
    ) async throws -> [CloudBuildRun] {
        let token = try ASCJWTGenerator.makeToken(credentials: credentials, now: now)
        let products = try await fetchProducts(token: token)
        guard !products.isEmpty else { return [] }

        enum ProductFetchOutcome: Sendable {
            case success([CloudBuildRun])
            case notFound
            case failure(Error)
        }

        let outcomes = await withTaskGroup(of: ProductFetchOutcome.self) { group in
            for product in products {
                group.addTask { [self] in
                    let iconURL = await self.fetchAppIconURL(appID: product.appID, token: token)
                    let enriched = ASCProduct(id: product.id, name: product.name, appID: product.appID, appIconURL: iconURL)
                    do {
                        let runs = try await self.fetchBuildRuns(for: enriched, limit: runsPerProduct, token: token)
                        return .success(runs)
                    } catch ASCClientError.httpError(404, _) {
                        return .notFound
                    } catch {
                        return .failure(error)
                    }
                }
            }
            var collected: [ProductFetchOutcome] = []
            for await outcome in group {
                collected.append(outcome)
            }
            return collected
        }

        var allRuns: [CloudBuildRun] = []
        var succeededCount = 0
        var firstError: Error?
        for outcome in outcomes {
            switch outcome {
            case .success(let runs):
                succeededCount += 1
                allRuns.append(contentsOf: runs)
            case .notFound:
                continue
            case .failure(let error):
                if firstError == nil { firstError = error }
            }
        }

        if succeededCount == 0, let firstError {
            throw firstError
        }
        return allRuns
    }

    /// Fetches all Xcode Cloud products visible to the API key, sorted alphabetically by name.
    public func fetchDiscoveredProducts(
        credentials: ASCCredentials,
        now: Date = Date()
    ) async throws -> [ASCProduct] {
        let token = try ASCJWTGenerator.makeToken(credentials: credentials, now: now)
        let products = try await fetchProducts(token: token)
        return products.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    /// Verifies credentials and returns the count of discovered Xcode Cloud products.
    public func testConnection(credentials: ASCCredentials) async throws -> Int {
        try await fetchDiscoveredProducts(credentials: credentials).count
    }

    /// Fetches deeper chronological build run history for a single Xcode Cloud product.
    public func fetchProjectBuildRuns(
        credentials: ASCCredentials,
        productID: String,
        productName: String,
        appIconURL: URL? = nil,
        limit: Int = 25,
        now: Date = Date()
    ) async throws -> [CloudBuildRun] {
        let token = try ASCJWTGenerator.makeToken(credentials: credentials, now: now)
        let product = ASCProduct(id: productID, name: productName, appIconURL: appIconURL)
        return try await fetchBuildRuns(for: product, limit: limit, token: token)
    }

    private func fetchProducts(token: String) async throws -> [ASCProduct] {
        let url = baseURL.appending(path: "ciProducts").appending(queryItems: [
            URLQueryItem(name: "limit", value: "200"),
            URLQueryItem(name: "include", value: "app")
        ])
        let data = try await get(url: url, token: token)
        return try Self.decodeProducts(from: data)
    }

    private func fetchAppIconURL(appID: String?, token: String) async -> URL? {
        guard let appID, !appID.isEmpty else { return nil }
        let url = baseURL.appending(path: "apps/\(appID)/builds").appending(queryItems: [
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "sort", value: "-uploadedDate"),
            URLQueryItem(name: "fields[builds]", value: "iconAssetToken")
        ])
        guard let data = try? await get(url: url, token: token) else { return nil }
        return Self.decodeAppIconURL(from: data)
    }

    private func fetchBuildRuns(
        for product: ASCProduct,
        limit: Int,
        token: String
    ) async throws -> [CloudBuildRun] {
        let url = baseURL
            .appending(path: "ciProducts/\(product.id)/buildRuns")
            .appending(queryItems: [
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "sort", value: "-number"),
                URLQueryItem(name: "include", value: "workflow,sourceBranchOrTag")
            ])
        let data = try await get(url: url, token: token)
        return try Self.decodeBuildRuns(from: data, product: product)
    }

    private func get(url: URL, token: String) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ASCClientError.httpError(0, "Invalid HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: data.prefix(240), encoding: .utf8) ?? "Request failed"
            throw ASCClientError.httpError(http.statusCode, message)
        }
        return data
    }

    // MARK: - Testable Decoders

    public static func decodeProducts(from data: Data) throws -> [ASCProduct] {
        do {
            let envelope = try JSONDecoder().decode(ASCProductListResponse.self, from: data)
            return envelope.data.map {
                ASCProduct(
                    id: $0.id,
                    name: $0.attributes.name,
                    appID: $0.relationships?.app?.data?.id
                )
            }
        } catch {
            throw ASCClientError.decodingFailed(error.localizedDescription)
        }
    }

    public static func decodeAppIconURL(from data: Data, size: Int = 128) -> URL? {
        guard let response = try? JSONDecoder().decode(ASCAppBuildsIconResponse.self, from: data),
              let template = response.data.first?.attributes?.iconAssetToken?.templateUrl,
              !template.isEmpty else {
            return nil
        }
        let resolved = template
            .replacingOccurrences(of: "{w}", with: "\(size)")
            .replacingOccurrences(of: "{h}", with: "\(size)")
            .replacingOccurrences(of: "{f}", with: "png")
        return URL(string: resolved)
    }

    public static func decodeBuildRuns(from data: Data, product: ASCProduct) throws -> [CloudBuildRun] {
        let envelope: ASCBuildRunsResponse
        do {
            envelope = try JSONDecoder().decode(ASCBuildRunsResponse.self, from: data)
        } catch {
            throw ASCClientError.decodingFailed(error.localizedDescription)
        }

        var workflows: [String: String] = [:]
        var branches: [String: String] = [:]
        for item in envelope.included ?? [] {
            if item.type == "ciWorkflows", let name = item.attributes?.name {
                workflows[item.id] = name
            } else if item.type == "scmGitReferences", let name = item.attributes?.name {
                branches[item.id] = name
            }
        }

        return envelope.data.map { raw in
            let workflowID = raw.relationships?.workflow?.data?.id
            let branchID = raw.relationships?.sourceBranchOrTag?.data?.id
            let workflowName = workflowID.flatMap { workflows[$0] } ?? "Xcode Cloud"
            let branch = branchID.flatMap { branches[$0] }

            let created = parseISO8601(raw.attributes.createdDate) ?? Date()
            let started = parseISO8601(raw.attributes.startedDate)
            let finished = parseISO8601(raw.attributes.finishedDate)
            let state = mapState(
                progress: raw.attributes.executionProgress,
                completion: raw.attributes.completionStatus
            )
            let commit = raw.attributes.sourceCommit
            let webURL = commit?.htmlUrl.flatMap(URL.init(string:))
                ?? URL(string: "https://appstoreconnect.apple.com")

            return CloudBuildRun(
                id: raw.id,
                projectID: product.id,
                projectName: product.name,
                workflowName: workflowName,
                buildNumber: raw.attributes.number,
                state: state,
                branch: branch,
                commitSHA: commit?.commitSha,
                commitMessage: commit?.message?.components(separatedBy: .newlines).first,
                startedAt: started,
                finishedAt: finished,
                createdAt: created,
                webURL: webURL,
                source: .appStoreConnect,
                appIconURL: product.appIconURL
            )
        }
    }

    static func mapState(progress: String?, completion: String?) -> BuildState {
        switch progress?.uppercased() {
        case "PENDING":
            return .queued
        case "RUNNING":
            return .running
        case "COMPLETE":
            switch completion?.uppercased() {
            case "SUCCEEDED":
                return .succeeded
            case "CANCELED", "SKIPPED":
                return .canceled
            case "FAILED", "ERRORED":
                return .failed
            default:
                return .succeeded
            }
        default:
            return .queued
        }
    }

    private static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: raw)
    }
}

public struct ASCProduct: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let appID: String?
    public let appIconURL: URL?

    public init(id: String, name: String, appID: String? = nil, appIconURL: URL? = nil) {
        self.id = id
        self.name = name
        self.appID = appID
        self.appIconURL = appIconURL
    }
}

private struct ASCProductListResponse: Decodable {
    let data: [Item]
    struct Item: Decodable {
        let id: String
        let attributes: Attributes
        let relationships: Relationships?
        struct Attributes: Decodable {
            let name: String
        }
        struct Relationships: Decodable {
            let app: RelationshipRef?
            struct RelationshipRef: Decodable {
                let data: ResourceID?
            }
            struct ResourceID: Decodable {
                let id: String
            }
        }
    }
}

private struct ASCAppBuildsIconResponse: Decodable {
    let data: [BuildItem]
    struct BuildItem: Decodable {
        let attributes: Attributes?
        struct Attributes: Decodable {
            let iconAssetToken: IconToken?
            struct IconToken: Decodable {
                let templateUrl: String?
            }
        }
    }
}

private struct ASCBuildRunsResponse: Decodable {
    let data: [BuildRunItem]
    let included: [IncludedItem]?

    struct BuildRunItem: Decodable {
        let id: String
        let attributes: Attributes
        let relationships: Relationships?

        struct Attributes: Decodable {
            let number: Int?
            let createdDate: String?
            let startedDate: String?
            let finishedDate: String?
            let executionProgress: String?
            let completionStatus: String?
            let sourceCommit: SourceCommit?

            struct SourceCommit: Decodable {
                let commitSha: String?
                let message: String?
                let htmlUrl: String?
            }
        }

        struct Relationships: Decodable {
            let workflow: RelationshipRef?
            let sourceBranchOrTag: RelationshipRef?

            struct RelationshipRef: Decodable {
                let data: ResourceID?
            }

            struct ResourceID: Decodable {
                let id: String
            }
        }
    }

    struct IncludedItem: Decodable {
        let id: String
        let type: String
        let attributes: Attributes?

        struct Attributes: Decodable {
            let name: String?
        }
    }
}
