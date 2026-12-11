import Foundation

/// Reason why a project's displayed build state should be treated as stale rather than live.
public enum StaleReason: String, Codable, Hashable, Sendable {
    case authExpired
    case refreshFailed
    case cached

    public var badgeLabel: String {
        switch self {
        case .authExpired: return "Auth expired"
        case .refreshFailed: return "Stale"
        case .cached: return "Stale"
        }
    }

    public var summaryLabel: String {
        switch self {
        case .authExpired: return "ASC auth expired"
        case .refreshFailed: return "Refresh failed"
        case .cached: return "Cached snapshot"
        }
    }
}

/// Per-project freshness metadata so each app displays its own last-checked time
/// and explicitly marks cached builds stale when App Store Connect auth expires or polling fails.
public struct ProjectFreshness: Codable, Hashable, Sendable {
    public let projectID: String
    public let lastCheckedAt: Date
    public let source: BuildDataSource
    public let staleReason: StaleReason?
    public let errorMessage: String?

    public init(
        projectID: String,
        lastCheckedAt: Date,
        source: BuildDataSource,
        staleReason: StaleReason? = nil,
        errorMessage: String? = nil
    ) {
        self.projectID = projectID
        self.lastCheckedAt = lastCheckedAt
        self.source = source
        self.staleReason = staleReason
        self.errorMessage = errorMessage
    }

    public var isStale: Bool {
        staleReason != nil
    }
}

/// Pure helpers for classifying refresh failures and maintaining per-project freshness maps.
public enum FreshnessTracker {
    public static func classify(error: Error) -> StaleReason {
        if let ascError = error as? ASCClientError {
            if case .httpError(let code, _) = ascError, code == 401 || code == 403 {
                return .authExpired
            }
            return .refreshFailed
        }
        if error is ASCJWTError {
            return .authExpired
        }
        return .refreshFailed
    }

    /// Seeds per-project freshness when restoring a persisted snapshot on launch.
    public static func seedFromSnapshot(_ snapshot: BeaconStateSnapshot?) -> [String: ProjectFreshness] {
        guard let snapshot else { return [:] }
        if let stored = snapshot.projectFreshness, !stored.isEmpty {
            return stored
        }
        var seeded: [String: ProjectFreshness] = [:]
        for group in ProjectBuildGroup.group(snapshot.builds) {
            seeded[group.projectID] = ProjectFreshness(
                projectID: group.projectID,
                lastCheckedAt: snapshot.updatedAt,
                source: group.primarySource,
                staleReason: nil,
                errorMessage: nil
            )
        }
        return seeded
    }

    /// Updates freshness for every project covered by a successful fetch.
    public static func applyingFreshRuns(
        _ runs: [CloudBuildRun],
        checkedAt: Date,
        existing: [String: ProjectFreshness]
    ) -> [String: ProjectFreshness] {
        var updated = existing
        for group in ProjectBuildGroup.group(runs) {
            updated[group.projectID] = ProjectFreshness(
                projectID: group.projectID,
                lastCheckedAt: checkedAt,
                source: group.primarySource,
                staleReason: nil,
                errorMessage: nil
            )
        }
        return updated
    }

    /// Marks every cached project from a failed data source as stale while preserving
    /// each project's original `lastCheckedAt` timestamp.
    public static func markingSourceStale(
        existing: [String: ProjectFreshness],
        builds: [CloudBuildRun],
        source: BuildDataSource,
        reason: StaleReason,
        errorMessage: String?,
        fallbackCheckedAt: Date
    ) -> [String: ProjectFreshness] {
        var updated = existing
        let groups = ProjectBuildGroup.group(builds)
        for group in groups where group.primarySource == source {
            let previousCheckedAt = existing[group.projectID]?.lastCheckedAt ?? fallbackCheckedAt
            updated[group.projectID] = ProjectFreshness(
                projectID: group.projectID,
                lastCheckedAt: previousCheckedAt,
                source: source,
                staleReason: reason,
                errorMessage: errorMessage
            )
        }
        return updated
    }
}
