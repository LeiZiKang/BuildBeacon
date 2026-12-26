import Foundation

/// A targeted watcher registered by a coding agent (or user) for a specific project, branch, or commit.
public struct AgentWatchRule: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var agentLabel: String
    public var project: String?
    public var branch: String?
    public var commitPrefix: String?
    public var webhookURL: URL?
    public var shellCommand: String?
    public var oneShot: Bool
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        agentLabel: String,
        project: String? = nil,
        branch: String? = nil,
        commitPrefix: String? = nil,
        webhookURL: URL? = nil,
        shellCommand: String? = nil,
        oneShot: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.agentLabel = agentLabel
        self.project = Self.clean(project)
        self.branch = Self.clean(branch)
        self.commitPrefix = Self.clean(commitPrefix)?.lowercased()
        self.webhookURL = webhookURL
        self.shellCommand = Self.clean(shellCommand)
        self.oneShot = oneShot
        self.createdAt = createdAt
    }

    public func matches(_ build: CloudBuildRun) -> Bool {
        if let project {
            let needle = project.lowercased()
            let nameMatch = build.projectName.lowercased() == needle || build.projectName.lowercased().contains(needle)
            let id = build.projectID.lowercased()
            let idMatch = id == needle || id.hasSuffix("/\(needle)")
                || GitHubActionsProvider.repoFullName(fromProjectID: id) == needle
            guard nameMatch || idMatch else { return false }
        }
        if let branch {
            guard build.branch?.lowercased() == branch.lowercased() else { return false }
        }
        if let commitPrefix {
            guard let sha = build.commitSHA?.lowercased(), sha.hasPrefix(commitPrefix) else { return false }
        }
        return true
    }

    private static func clean(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

/// Structured JSON payload written to `events.jsonl` and POSTed to agent webhooks on build completion.
public struct AgentBuildEvent: Codable, Equatable, Sendable {
    public let event: String
    public let emittedAt: Date
    public let build: CloudBuildRun
    public let previousState: BuildState
    public let durationSeconds: Int?
    public let matchedWatchID: String?
    public let matchedAgentLabel: String?
    public let diagnostics: BuildFailureDiagnostics?

    public init(
        event: String = "xcode_cloud.build.completed",
        emittedAt: Date = Date(),
        build: CloudBuildRun,
        previousState: BuildState,
        matchedWatchID: String? = nil,
        matchedAgentLabel: String? = nil,
        diagnostics: BuildFailureDiagnostics? = nil
    ) {
        self.event = event
        self.emittedAt = emittedAt
        self.build = build
        self.previousState = previousState
        self.durationSeconds = build.duration(now: emittedAt).map { Int($0.rounded()) }
        self.matchedWatchID = matchedWatchID
        self.matchedAgentLabel = matchedAgentLabel
        self.diagnostics = diagnostics
    }
}

/// Non-secret live snapshot written atomically to `~/.buildbeacon/state.json`.
public struct BeaconStateSnapshot: Codable, Equatable, Sendable {
    public let updatedAt: Date
    public let runningCount: Int
    public let queuedCount: Int
    public let failedLatestProjects: Int
    public let totalProjects: Int
    public let builds: [CloudBuildRun]
    public let projectFreshness: [String: ProjectFreshness]?
    public let computeBudget: ComputeBudgetSnapshot?

    public init(
        updatedAt: Date = Date(),
        builds: [CloudBuildRun],
        projectFreshness: [String: ProjectFreshness]? = nil,
        computeBudget: ComputeBudgetSnapshot? = nil
    ) {
        let summary = DashboardSummary.from(runs: builds, freshness: projectFreshness ?? [:])
        self.updatedAt = updatedAt
        self.runningCount = summary.runningCount
        self.queuedCount = summary.queuedCount
        self.failedLatestProjects = summary.failedLatestProjects
        self.totalProjects = summary.totalProjects
        self.builds = builds
        self.projectFreshness = projectFreshness
        self.computeBudget = computeBudget
    }
}

/// File-backed local event bus under `~/.buildbeacon/` shared between BuildBeacon.app and the `buildbeacon` CLI.
///
/// Only non-secret build metadata is stored here; App Store Connect `.p8` keys never leave macOS Keychain.
public struct AgentEventBus: Sendable {
    public let baseDirectory: URL

    public init(baseDirectory: URL = AgentEventBus.defaultDirectory) {
        self.baseDirectory = baseDirectory
    }

    public static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".buildbeacon", directoryHint: .isDirectory)
    }

    public var stateFileURL: URL { baseDirectory.appending(path: "state.json") }
    public var eventsFileURL: URL { baseDirectory.appending(path: "events.jsonl") }
    public var watchesFileURL: URL { baseDirectory.appending(path: "watches.json") }
    public var usageCacheFileURL: URL { baseDirectory.appending(path: "usage-cache.json") }
    public var diagnosticsDirectoryURL: URL {
        baseDirectory.appending(path: "diagnostics", directoryHint: .isDirectory)
    }

    public func diagnosticsFileURL(forRunID runID: String) -> URL {
        let safe = Self.sanitizeRunID(runID)
        return diagnosticsDirectoryURL.appending(path: "\(safe).json")
    }

    public func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Snapshot

    public func writeSnapshot(
        builds: [CloudBuildRun],
        updatedAt: Date = Date(),
        projectFreshness: [String: ProjectFreshness]? = nil,
        computeBudget: ComputeBudgetSnapshot? = nil
    ) throws {
        try ensureDirectory()
        let snapshot = BeaconStateSnapshot(
            updatedAt: updatedAt,
            builds: builds,
            projectFreshness: projectFreshness,
            computeBudget: computeBudget
        )
        let data = try Self.makeEncoder(pretty: true).encode(snapshot)
        try data.write(to: stateFileURL, options: .atomic)
    }

    public func readSnapshot() -> BeaconStateSnapshot? {
        guard let data = try? Data(contentsOf: stateFileURL) else { return nil }
        return try? Self.makeDecoder().decode(BeaconStateSnapshot.self, from: data)
    }

    // MARK: - Events Log (JSONL)

    public func appendEvent(_ event: AgentBuildEvent) throws {
        try ensureDirectory()
        var lineData = try Self.makeEncoder(pretty: false).encode(event)
        lineData.append(0x0A) // newline

        if FileManager.default.fileExists(atPath: eventsFileURL.path) {
            let handle = try FileHandle(forWritingTo: eventsFileURL)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: lineData)
        } else {
            try lineData.write(to: eventsFileURL, options: .atomic)
        }
    }

    public func readEvents() -> [AgentBuildEvent] {
        guard let raw = try? String(contentsOf: eventsFileURL, encoding: .utf8) else { return [] }
        let decoder = Self.makeDecoder()
        return raw
            .split(whereSeparator: \.isNewline)
            .compactMap { line in
                try? decoder.decode(AgentBuildEvent.self, from: Data(line.utf8))
            }
    }

    // MARK: - Watches

    public func loadWatches() -> [AgentWatchRule] {
        (try? readWatches()) ?? []
    }

    public func readWatches() throws -> [AgentWatchRule] {
        guard FileManager.default.fileExists(atPath: watchesFileURL.path) else { return [] }
        return try Self.makeDecoder().decode([AgentWatchRule].self, from: Data(contentsOf: watchesFileURL))
    }

    // Use a stable lock file because atomic replacement changes the watches file's inode.
    private func withWatchLock<T>(_ operation: () throws -> T) throws -> T {
        try ensureDirectory()
        let fd = open(baseDirectory.appending(path: ".watches.lock").path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(fd) }
        guard flock(fd, LOCK_EX) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return try operation()
    }

    private func writeWatches(_ watches: [AgentWatchRule]) throws {
        let data = try Self.makeEncoder(pretty: true).encode(watches)
        try data.write(to: watchesFileURL, options: .atomic)
    }

    public func saveWatches(_ watches: [AgentWatchRule]) throws {
        try withWatchLock { try writeWatches(watches) }
    }

    @discardableResult
    public func addWatch(_ rule: AgentWatchRule) throws -> [AgentWatchRule] {
        try withWatchLock {
            var existing = try readWatches().filter { $0.id != rule.id }
            existing.append(rule)
            try writeWatches(existing)
            return existing
        }
    }

    public func removeWatch(id: String) throws -> [AgentWatchRule] {
        try removeWatches(ids: [id]).remaining
    }

    public func removeExistingWatch(id: String) throws -> Bool {
        try removeWatches(ids: [id]).removed
    }

    @discardableResult
    func removeWatches(ids: Set<String>) throws -> (remaining: [AgentWatchRule], removed: Bool) {
        try withWatchLock {
            let existing = try readWatches()
            let remaining = existing.filter { !ids.contains($0.id) }
            let changed = remaining.count != existing.count
            if changed { try writeWatches(remaining) }
            return (remaining, changed)
        }
    }

    public func readComputeUsageCache() -> [String: CachedRunComputeUsage] {
        guard let data = try? Data(contentsOf: usageCacheFileURL) else { return [:] }
        return (try? Self.makeDecoder().decode([String: CachedRunComputeUsage].self, from: data)) ?? [:]
    }

    public func writeComputeUsageCache(_ cache: [String: CachedRunComputeUsage]) throws {
        try ensureDirectory()
        let data = try Self.makeEncoder(pretty: true).encode(cache)
        try data.write(to: usageCacheFileURL, options: .atomic)
    }

    // MARK: - Failure Diagnostics Cache

    public func writeDiagnostics(_ diagnostics: BuildFailureDiagnostics) throws {
        try FileManager.default.createDirectory(at: diagnosticsDirectoryURL, withIntermediateDirectories: true)
        let data = try Self.makeEncoder(pretty: true).encode(diagnostics)
        try data.write(to: diagnosticsFileURL(forRunID: diagnostics.runID), options: .atomic)
    }

    public func readDiagnostics(forRunID runID: String) -> BuildFailureDiagnostics? {
        guard let data = try? Data(contentsOf: diagnosticsFileURL(forRunID: runID)) else { return nil }
        let result = try? Self.makeDecoder().decode(BuildFailureDiagnostics.self, from: data)
        return result?.runID == runID ? result : nil
    }

    func removeDiagnostics(forRunID id: String) {
        try? FileManager.default.removeItem(at: diagnosticsFileURL(forRunID: id))
    }

    public func readAllDiagnostics() -> [String: BuildFailureDiagnostics] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: diagnosticsDirectoryURL,
            includingPropertiesForKeys: nil
        ) else {
            return [:]
        }
        let decoder = Self.makeDecoder()
        var result: [String: BuildFailureDiagnostics] = [:]
        for url in urls where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let decoded = try? decoder.decode(BuildFailureDiagnostics.self, from: data) else {
                continue
            }
            result[decoded.runID] = decoded
        }
        return result
    }

    public func pruneDiagnostics(keepingRunIDs activeIDs: Set<String>, maxFiles: Int = 80) {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: diagnosticsDirectoryURL,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            return
        }
        let jsonFiles = urls.filter { $0.pathExtension == "json" }
        guard jsonFiles.count > maxFiles else { return }

        let keepNames = Set(activeIDs.map { "\(Self.sanitizeRunID($0)).json" })
        let sorted = jsonFiles.sorted { lhs, rhs in
            let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lDate > rDate
        }
        for url in sorted.dropFirst(maxFiles) where !keepNames.contains(url.lastPathComponent) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func sanitizeRunID(_ raw: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
        let scalars = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let cleaned = String(scalars)
        return cleaned.isEmpty ? "unknown" : cleaned
    }

    public static func makeEncoder(pretty: Bool) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return encoder
    }

    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
