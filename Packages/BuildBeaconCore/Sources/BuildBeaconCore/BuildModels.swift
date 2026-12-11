import Foundation

/// Execution and outcome state of a single Xcode Cloud build run.
public enum BuildState: String, Codable, Hashable, Sendable, CaseIterable {
    case queued
    case running
    case succeeded
    case failed
    case canceled

    public var isActive: Bool {
        self == .queued || self == .running
    }

    public var sortPriority: Int {
        switch self {
        case .running: return 0
        case .queued: return 1
        case .failed: return 2
        case .succeeded: return 3
        case .canceled: return 4
        }
    }

    public var label: String {
        switch self {
        case .queued: return "Queued"
        case .running: return "Running"
        case .succeeded: return "Succeeded"
        case .failed: return "Failed"
        case .canceled: return "Canceled"
        }
    }

    public var symbolName: String {
        switch self {
        case .queued: return "clock.fill"
        case .running: return "arrow.trianglehead.2.clockwise.rotate.90.circle.fill"
        case .succeeded: return "checkmark.circle.fill"
        case .failed: return "xmark.octagon.fill"
        case .canceled: return "minus.circle.fill"
        }
    }
}

/// Which backend discovered the build run.
public enum BuildDataSource: String, Codable, Hashable, Sendable {
    case appStoreConnect
    case githubChecks
    case githubActions

    public var displayName: String {
        switch self {
        case .appStoreConnect: return "App Store Connect"
        case .githubChecks: return "GitHub Checks"
        case .githubActions: return "GitHub Actions"
        }
    }

    public var shortBadgeLabel: String {
        switch self {
        case .appStoreConnect, .githubChecks: return "Xcode Cloud"
        case .githubActions: return "Actions"
        }
    }

    public var symbolName: String {
        switch self {
        case .appStoreConnect, .githubChecks: return "cloud"
        case .githubActions: return "bolt.circle"
        }
    }
}

/// Normalized snapshot of one Xcode Cloud build run across any project.
public struct CloudBuildRun: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let projectID: String
    public let projectName: String
    public let workflowName: String
    public let buildNumber: Int?
    public let state: BuildState
    public let branch: String?
    public let commitSHA: String?
    public let commitMessage: String?
    public let startedAt: Date?
    public let finishedAt: Date?
    public let createdAt: Date
    public let webURL: URL?
    public let source: BuildDataSource
    public let appIconURL: URL?
    public let failureSummary: String?

    public init(
        id: String,
        projectID: String,
        projectName: String,
        workflowName: String,
        buildNumber: Int? = nil,
        state: BuildState,
        branch: String? = nil,
        commitSHA: String? = nil,
        commitMessage: String? = nil,
        startedAt: Date? = nil,
        finishedAt: Date? = nil,
        createdAt: Date,
        webURL: URL? = nil,
        source: BuildDataSource,
        appIconURL: URL? = nil,
        failureSummary: String? = nil
    ) {
        self.id = id
        self.projectID = projectID
        self.projectName = projectName
        self.workflowName = workflowName
        self.buildNumber = buildNumber
        self.state = state
        self.branch = branch
        self.commitSHA = commitSHA
        self.commitMessage = commitMessage
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.createdAt = createdAt
        self.webURL = webURL
        self.source = source
        self.appIconURL = appIconURL
        self.failureSummary = failureSummary
    }

    /// Returns a copy with an updated single-line failure summary attached.
    public func withFailureSummary(_ summary: String?) -> CloudBuildRun {
        CloudBuildRun(
            id: id,
            projectID: projectID,
            projectName: projectName,
            workflowName: workflowName,
            buildNumber: buildNumber,
            state: state,
            branch: branch,
            commitSHA: commitSHA,
            commitMessage: commitMessage,
            startedAt: startedAt,
            finishedAt: finishedAt,
            createdAt: createdAt,
            webURL: webURL,
            source: source,
            appIconURL: appIconURL,
            failureSummary: summary
        )
    }

    public func matchesSearch(_ query: String, watchedBy: [String] = []) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return true }
        let fields: [String?] = [
            projectName,
            workflowName,
            branch,
            commitSHA,
            commitMessage,
            failureSummary,
            source.displayName,
            state.label
        ]
        if fields.compactMap({ $0 }).contains(where: { $0.lowercased().contains(needle) }) {
            return true
        }
        return watchedBy.contains { $0.lowercased().contains(needle) }
    }

    public var shortSHA: String? {
        guard let commitSHA, !commitSHA.isEmpty else { return nil }
        return String(commitSHA.prefix(7))
    }

    /// Canonical start timestamp for the build action (falls back to creation time while queued).
    public var effectiveStartDate: Date {
        startedAt ?? createdAt
    }

    /// Formats the build start timestamp in 24-hour English style, e.g. "Dec 10, 2026, 19:35".
    public func formattedStartTime(
        timeZone: TimeZone = .current,
        locale: Locale = Locale(identifier: "en_US_POSIX")
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "MMM d, yyyy, HH:mm"
        return formatter.string(from: effectiveStartDate)
    }

    public func duration(now: Date = Date()) -> TimeInterval? {
        let anchor = effectiveStartDate
        let end = state.isActive ? now : (finishedAt ?? now)
        let delta = end.timeIntervalSince(anchor)
        return delta >= 0 ? delta : nil
    }

    public func formattedDuration(now: Date = Date()) -> String {
        guard let seconds = duration(now: now) else { return "—" }
        let total = Int(seconds.rounded(.down))
        let mins = total / 60
        let secs = total % 60
        if mins >= 60 {
            let hrs = mins / 60
            return "\(hrs)h \(mins % 60)m"
        }
        if mins > 0 {
            return "\(mins)m \(String(format: "%02d", secs))s"
        }
        return "\(secs)s"
    }
}

/// Builds grouped by project, ordered with active projects first.
public struct ProjectBuildGroup: Identifiable, Hashable, Sendable {
    public var id: String { projectID }
    public let projectID: String
    public let projectName: String
    public let builds: [CloudBuildRun]

    public var activeCount: Int {
        builds.filter(\.state.isActive).count
    }

    public var latestBuild: CloudBuildRun? {
        builds.first
    }

    public var hasFailure: Bool {
        latestBuild?.state == .failed
    }

    public var appIconURL: URL? {
        builds.compactMap(\.appIconURL).first
    }

    public var primaryBranch: String {
        latestBuild?.branch ?? "main"
    }

    public var primarySource: BuildDataSource {
        latestBuild?.source ?? .appStoreConnect
    }

    /// Success rate across terminal (succeeded/failed) runs, nil when no terminal runs exist.
    public static func successRate(for runs: [CloudBuildRun]) -> Double? {
        let terminal = runs.filter { $0.state == .succeeded || $0.state == .failed }
        guard !terminal.isEmpty else { return nil }
        let passed = terminal.filter { $0.state == .succeeded }.count
        return Double(passed) / Double(terminal.count)
    }

    /// Average duration across completed runs with valid timing data.
    public static func averageDuration(for runs: [CloudBuildRun], now: Date = Date()) -> TimeInterval? {
        let durations = runs
            .filter { !$0.state.isActive }
            .compactMap { $0.duration(now: now) }
            .filter { $0 > 0 }
        guard !durations.isEmpty else { return nil }
        return durations.reduce(0, +) / Double(durations.count)
    }

    public static func group(_ runs: [CloudBuildRun]) -> [ProjectBuildGroup] {
        let grouped = Dictionary(grouping: runs, by: \.projectID)
        return grouped.compactMap { projectID, items in
            guard let first = items.first else { return nil }
            let sorted = items.sorted { lhs, rhs in
                if lhs.state.isActive != rhs.state.isActive {
                    return lhs.state.isActive
                }
                return lhs.createdAt > rhs.createdAt
            }
            return ProjectBuildGroup(projectID: projectID, projectName: first.projectName, builds: sorted)
        }
        .sorted { lhs, rhs in
            if lhs.activeCount != rhs.activeCount {
                return lhs.activeCount > rhs.activeCount
            }
            if lhs.hasFailure != rhs.hasFailure {
                return lhs.hasFailure
            }
            let lhsDate = lhs.latestBuild?.createdAt ?? .distantPast
            let rhsDate = rhs.latestBuild?.createdAt ?? .distantPast
            return lhsDate > rhsDate
        }
    }
}

/// Top-level rollup used by the menu bar icon badge and Wallboard summary strip.
public struct DashboardSummary: Equatable, Sendable {
    public let runningCount: Int
    public let queuedCount: Int
    public let failedLatestProjects: Int
    public let totalProjects: Int
    public let staleProjects: Int
    public let hasAuthExpiration: Bool

    public init(
        runningCount: Int,
        queuedCount: Int,
        failedLatestProjects: Int,
        totalProjects: Int,
        staleProjects: Int = 0,
        hasAuthExpiration: Bool = false
    ) {
        self.runningCount = runningCount
        self.queuedCount = queuedCount
        self.failedLatestProjects = failedLatestProjects
        self.totalProjects = totalProjects
        self.staleProjects = staleProjects
        self.hasAuthExpiration = hasAuthExpiration
    }

    public var activeCount: Int { runningCount + queuedCount }

    /// True when every tracked project is stale (for example, ASC auth expired).
    public var isAllStale: Bool {
        totalProjects > 0 && staleProjects >= totalProjects
    }

    public var hasStaleProjects: Bool {
        staleProjects > 0
    }

    public var menuBarBadgeText: String? {
        guard !isAllStale else { return nil }
        return activeCount > 0 ? "\(activeCount)" : nil
    }

    public var headline: String {
        if isAllStale {
            return hasAuthExpiration ? "ASC auth expired · Stale" : "Stale · \(totalProjects) cached"
        }
        if runningCount > 0 && queuedCount > 0 {
            return "\(runningCount) running · \(queuedCount) queued"
        }
        if runningCount > 0 {
            return runningCount == 1 ? "1 build running" : "\(runningCount) builds running"
        }
        if queuedCount > 0 {
            return queuedCount == 1 ? "1 build queued" : "\(queuedCount) builds queued"
        }
        if failedLatestProjects > 0 {
            return failedLatestProjects == 1 ? "1 project needs attention" : "\(failedLatestProjects) projects need attention"
        }
        if hasStaleProjects {
            return "\(staleProjects) stale · \(totalProjects) projects"
        }
        return totalProjects > 0 ? "All clear across \(totalProjects) projects" : "No Xcode Cloud builds yet"
    }

    public static func from(
        runs: [CloudBuildRun],
        freshness: [String: ProjectFreshness] = [:]
    ) -> DashboardSummary {
        let groups = ProjectBuildGroup.group(runs)
        let staleCount = groups.filter { freshness[$0.projectID]?.isStale == true }.count
        let authExpired = groups.contains { freshness[$0.projectID]?.staleReason == .authExpired }
        let freshGroups = groups.filter { freshness[$0.projectID]?.isStale != true }
        let freshRuns = runs.filter { freshness[$0.projectID]?.isStale != true }
        let running = freshRuns.filter { $0.state == .running }.count
        let queued = freshRuns.filter { $0.state == .queued }.count
        let failed = freshGroups.filter(\.hasFailure).count
        return DashboardSummary(
            runningCount: running,
            queuedCount: queued,
            failedLatestProjects: failed,
            totalProjects: groups.count,
            staleProjects: staleCount,
            hasAuthExpiration: authExpired
        )
    }
}

/// Emitted when an active build finishes so the macOS app can post a native notification.
public struct BuildCompletionEvent: Equatable, Sendable {
    public let build: CloudBuildRun
    public let previousState: BuildState

    public init(build: CloudBuildRun, previousState: BuildState) {
        self.build = build
        self.previousState = previousState
    }
}
