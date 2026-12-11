import Foundation

extension BuildMonitorStore {
    private static let budgetRefreshInterval: TimeInterval = 15 * 60

    /// Refreshes the monthly Xcode Cloud compute-hour estimate (throttled to every 15 minutes unless forced).
    public func refreshComputeBudget(force: Bool = false, now: Date = Date()) async {
        guard preferences.showComputeBudget else { return }
        if isPreviewMode {
            computeBudget = SampleBuildFixtures.computeBudgetSnapshot(
                budgetHours: preferences.computeBudgetHours,
                resetDay: preferences.computeBudgetResetDay,
                now: now
            )
            return
        }
        guard preferences.useAppStoreConnect,
              let creds = keychain.load(),
              creds.isComplete else {
            return
        }
        guard !isRefreshingBudget else { return }
        if !force,
           let last = computeBudget,
           last.budgetHours == preferences.computeBudgetHours,
           now.timeIntervalSince(last.updatedAt) < Self.budgetRefreshInterval {
            return
        }

        isRefreshingBudget = true
        defer { isRefreshingBudget = false }

        let existingCache = eventBus.readComputeUsageCache()
        if let result = try? await ascClient.fetchCycleComputeUsage(
            credentials: creds,
            budgetHours: preferences.computeBudgetHours,
            resetDay: preferences.computeBudgetResetDay,
            existingCache: existingCache,
            now: now
        ) {
            computeBudget = result.snapshot
            try? eventBus.writeComputeUsageCache(result.updatedCache)
            try? eventBus.writeSnapshot(
                builds: builds,
                updatedAt: lastUpdated ?? now,
                projectFreshness: projectFreshness,
                computeBudget: result.snapshot
            )
        }
    }

    /// Recomputes the displayed budget immediately from disk cache when user changes plan hours or reset day.
    public func recalculateComputeBudgetFromCache(now: Date = Date()) {
        if isPreviewMode {
            computeBudget = SampleBuildFixtures.computeBudgetSnapshot(
                budgetHours: preferences.computeBudgetHours,
                resetDay: preferences.computeBudgetResetDay,
                now: now
            )
            return
        }
        let cached = eventBus.readComputeUsageCache()
        guard !cached.isEmpty else { return }
        let cycle = ComputeCycleWindow.current(resetDay: preferences.computeBudgetResetDay, now: now)
        computeBudget = ComputeBudgetSnapshot.aggregate(
            records: Array(cached.values),
            cycle: cycle,
            budgetHours: preferences.computeBudgetHours,
            updatedAt: computeBudget?.updatedAt ?? now
        )
    }
}
