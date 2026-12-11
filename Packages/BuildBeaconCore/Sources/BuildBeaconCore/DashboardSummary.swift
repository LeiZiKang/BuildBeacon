import Foundation

/// Top-level rollup used by the menu bar icon badge and Wallboard summary strip.
public struct DashboardSummary: Equatable, Sendable {
    public let runningCount: Int
    public let queuedCount: Int
    public let failedLatestProjects: Int
    public let totalProjects: Int
    public let staleProjects: Int
    public let hasAuthExpiration: Bool
    public let activeGitHubActionsCount: Int
    public let failedGitHubActionsProjects: Int

    public init(
        runningCount: Int,
        queuedCount: Int,
        failedLatestProjects: Int,
        totalProjects: Int,
        staleProjects: Int = 0,
        hasAuthExpiration: Bool = false,
        activeGitHubActionsCount: Int = 0,
        failedGitHubActionsProjects: Int = 0
    ) {
        self.runningCount = runningCount
        self.queuedCount = queuedCount
        self.failedLatestProjects = failedLatestProjects
        self.totalProjects = totalProjects
        self.staleProjects = staleProjects
        self.hasAuthExpiration = hasAuthExpiration
        self.activeGitHubActionsCount = activeGitHubActionsCount
        self.failedGitHubActionsProjects = failedGitHubActionsProjects
    }

    public var activeCount: Int { runningCount + queuedCount }

    /// True when every currently active build belongs to GitHub Actions (not Xcode Cloud).
    public var isGitHubActionsOnlyActive: Bool {
        activeCount > 0 && activeGitHubActionsCount == activeCount
    }

    /// True when idle (no active builds) and every failing latest project is a GitHub Actions repo.
    public var isGitHubActionsOnlyFailed: Bool {
        activeCount == 0 && failedLatestProjects > 0 && failedGitHubActionsProjects == failedLatestProjects
    }

    /// Uses the GitHub mark in the menu bar only when GitHub Actions exclusively owns the active or failed state.
    public var prefersGitHubGlyph: Bool {
        !isAllStale && (isGitHubActionsOnlyActive || isGitHubActionsOnlyFailed)
    }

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
        let activeGHA = freshRuns.filter { $0.state.isActive && $0.source == .githubActions }.count
        let failedGHA = freshGroups.filter { $0.hasFailure && $0.primarySource == .githubActions }.count
        return DashboardSummary(
            runningCount: running,
            queuedCount: queued,
            failedLatestProjects: failed,
            totalProjects: groups.count,
            staleProjects: staleCount,
            hasAuthExpiration: authExpired,
            activeGitHubActionsCount: activeGHA,
            failedGitHubActionsProjects: failedGHA
        )
    }
}
