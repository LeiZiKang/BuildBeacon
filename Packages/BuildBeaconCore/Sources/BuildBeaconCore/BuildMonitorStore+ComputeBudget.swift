import Foundation

extension BuildMonitorStore {
    private static let budgetRefreshInterval: TimeInterval = 15 * 60

    /// Loads every Xcode Cloud product accessible to the saved (or supplied) ASC API key.
    public func loadASCProducts(using credentials: ASCCredentials? = nil) async {
        if isPreviewMode {
            ascProducts = Self.deriveASCProducts(from: builds)
            ascProductsError = nil
            return
        }
        guard !isLoadingASCProducts else { return }
        guard let creds = credentials ?? keychain.load(), creds.isComplete else {
            ascProducts = []
            ascProductsError = nil
            return
        }

        isLoadingASCProducts = true
        ascProductsError = nil
        defer { isLoadingASCProducts = false }

        do {
            ascProducts = try await ascClient.fetchDiscoveredProducts(credentials: creds)
        } catch {
            ascProductsError = error.localizedDescription
        }
    }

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
           !(last.dailyBreakdown.isEmpty && last.totalRuns > 0),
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
            computeRatio: preferences.computeRatio,
            calibrationAnchor: preferences.computeCalibrationAnchor,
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

    /// Upgrades a legacy uncalibrated v0.6.0 budget snapshot (missing dailyBreakdown) on launch
    /// immediately from the local usage cache so users do not wait 15 minutes for the next refresh.
    func recalculateLegacyBudgetIfNeeded(now: Date = Date()) {
        guard let existing = computeBudget,
              existing.dailyBreakdown.isEmpty,
              existing.totalRuns > 0 else {
            return
        }
        recalculateComputeBudgetFromCache(now: now)
    }

    /// Recomputes the displayed budget immediately from disk cache when plan, reset day, or calibration changes.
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
        let updated = ComputeBudgetSnapshot.aggregate(
            records: Array(cached.values),
            cycle: cycle,
            budgetHours: preferences.computeBudgetHours,
            computeRatio: preferences.computeRatio,
            calibrationAnchor: preferences.computeCalibrationAnchor,
            updatedAt: computeBudget?.updatedAt ?? now
        )
        computeBudget = updated
        try? eventBus.writeSnapshot(
            builds: builds,
            updatedAt: lastUpdated ?? now,
            projectFreshness: projectFreshness,
            computeBudget: updated
        )
    }

    /// Calibrates the compute estimator against the exact figure shown on Apple's Xcode Cloud Usage page
    /// (e.g. "5h 22m") and learns the team's billed-to-wall-clock compute ratio for future builds.
    @discardableResult
    public func calibrateComputeBudget(realUsedInput: String, now: Date = Date()) -> String? {
        guard let billedSeconds = ComputeBudgetSnapshot.parseDurationInput(realUsedInput) else {
            return "Enter a duration like 5h 22m or 5.4"
        }
        let cycle = ComputeCycleWindow.current(resetDay: preferences.computeBudgetResetDay, now: now)
        let wallNow: Double
        if let existingWall = computeBudget?.wallSeconds, existingWall > 0 {
            wallNow = existingWall
        } else {
            let cached = eventBus.readComputeUsageCache().values.filter { $0.startedAt >= cycle.start && $0.startedAt < cycle.nextReset }
            wallNow = cached.reduce(0.0) { $0 + max(0, $1.computeSeconds) }
        }

        var updated = preferences
        if wallNow >= 300 {
            updated.computeRatio = min(1.0, max(0.10, billedSeconds / wallNow))
        }
        updated.computeCalibrationAnchor = ComputeCalibrationAnchor(
            cycleStart: cycle.start,
            billedSeconds: billedSeconds,
            wallSecondsAtCalibration: wallNow,
            calibratedAt: now
        )
        savePreferences(updated)
        recalculateComputeBudgetFromCache(now: now)
        return nil
    }

    public func resetComputeCalibration(now: Date = Date()) {
        var updated = preferences
        updated.computeRatio = ComputeBudgetSnapshot.defaultComputeRatio
        updated.computeCalibrationAnchor = nil
        savePreferences(updated)
        recalculateComputeBudgetFromCache(now: now)
    }
}
