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

    public var displayName: String {
        switch self {
        case .appStoreConnect: return "App Store Connect"
        case .githubChecks: return "GitHub Checks"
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
        appIconURL: URL? = nil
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

    public func duration(now: Date = Date()) -> TimeInterval? {
        let anchor = startedAt ?? createdAt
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

    public var activeCount: Int { runningCount + queuedCount }

    public var menuBarBadgeText: String? {
        activeCount > 0 ? "\(activeCount)" : nil
    }

    public var headline: String {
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
        return totalProjects > 0 ? "All clear across \(totalProjects) projects" : "No Xcode Cloud builds yet"
    }

    public static func from(runs: [CloudBuildRun]) -> DashboardSummary {
        let groups = ProjectBuildGroup.group(runs)
        let running = runs.filter { $0.state == .running }.count
        let queued = runs.filter { $0.state == .queued }.count
        let failed = groups.filter(\.hasFailure).count
        return DashboardSummary(
            runningCount: running,
            queuedCount: queued,
            failedLatestProjects: failed,
            totalProjects: groups.count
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

/// Pure in-memory demo datasets using fictional open-source app names for previews and testing.
public enum SampleBuildFixtures {
    public static func activeBoard(now: Date = Date()) -> [CloudBuildRun] {
        [
            CloudBuildRun(
                id: "run-kestrel-42",
                projectID: "proj-kestrel",
                projectName: "Kestrel Notes",
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 42,
                state: .running,
                branch: "main",
                commitSHA: "a91f4c2e",
                commitMessage: "Improve markdown table sync and keyboard shortcuts",
                startedAt: now.addingTimeInterval(-214),
                createdAt: now.addingTimeInterval(-230),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-pebble-19",
                projectID: "proj-pebble",
                projectName: "Pebble Timer",
                workflowName: "Default | iOS + watchOS",
                buildNumber: 19,
                state: .running,
                branch: "release/1.4",
                commitSHA: "3c80be11",
                commitMessage: "Add Live Activity countdown tint and watch complication",
                startedAt: now.addingTimeInterval(-88),
                createdAt: now.addingTimeInterval(-102),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-harbor-87",
                projectID: "proj-harbor",
                projectName: "Harbor Weather",
                workflowName: "Nightly Beta",
                buildNumber: 87,
                state: .queued,
                branch: "main",
                commitSHA: "f12d9a04",
                commitMessage: "Refine precipitation radar caching window",
                createdAt: now.addingTimeInterval(-24),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-loom-15",
                projectID: "proj-loom",
                projectName: "Loom Camera",
                workflowName: "Release Candidate",
                buildNumber: 15,
                state: .failed,
                branch: "feat/raw-lut",
                commitSHA: "7e02b5a9",
                commitMessage: "Metal LUT pipeline shader compilation fix",
                startedAt: now.addingTimeInterval(-1980),
                finishedAt: now.addingTimeInterval(-1720),
                createdAt: now.addingTimeInterval(-2000),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-kestrel-41",
                projectID: "proj-kestrel",
                projectName: "Kestrel Notes",
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 41,
                state: .succeeded,
                branch: "main",
                commitSHA: "61b8d30f",
                commitMessage: "Fix iCloud merge conflict badge layout",
                startedAt: now.addingTimeInterval(-5400),
                finishedAt: now.addingTimeInterval(-5012),
                createdAt: now.addingTimeInterval(-5420),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-drift-108",
                projectID: "proj-drift",
                projectName: "Drift Audio",
                workflowName: "macOS Direct Release",
                buildNumber: 108,
                state: .succeeded,
                branch: "main",
                commitSHA: "9a4c1d7e",
                commitMessage: "Lower AUv3 buffer latency on Apple Silicon",
                startedAt: now.addingTimeInterval(-9100),
                finishedAt: now.addingTimeInterval(-8650),
                createdAt: now.addingTimeInterval(-9120),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .githubChecks
            )
        ]
    }

    public static func allClearBoard(now: Date = Date()) -> [CloudBuildRun] {
        activeBoard(now: now).filter { $0.state == .succeeded }
    }
}
