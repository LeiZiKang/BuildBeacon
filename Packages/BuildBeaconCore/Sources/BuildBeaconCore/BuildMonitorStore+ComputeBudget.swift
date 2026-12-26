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
        guard let creds = credentials ?? keychain.load(), creds.isComplete else {
            ascProducts = []
            ascProductsError = nil
            return
        }

        let generation = ascCredentialGeneration
        let request = UUID()
        productRequest = request
        isLoadingASCProducts = true
        ascProductsError = nil
        defer { if productRequest == request { isLoadingASCProducts = false } }

        do {
            let products = try await ascClient.fetchDiscoveredProducts(credentials: creds)
            guard generation == ascCredentialGeneration, productRequest == request, !Task.isCancelled else { return }
            ascProducts = products
        } catch {
            guard generation == ascCredentialGeneration, productRequest == request, !Task.isCancelled else { return }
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
        guard force || !isRefreshingBudget else { return }
        let cycle = ComputeCycleWindow.current(resetDay: preferences.computeBudgetResetDay, now: now)
        if !force,
           let last = computeBudget,
           last.cycleStart == cycle.start, last.nextReset == cycle.nextReset,
           last.budgetHours == preferences.computeBudgetHours,
           !(last.dailyBreakdown.isEmpty && last.totalRuns > 0),
           now.timeIntervalSince(last.updatedAt) < Self.budgetRefreshInterval {
            return
        }

        let generation = ascCredentialGeneration
        let request = UUID()
        budgetRequest = request
        let settings = preferences
        isRefreshingBudget = true
        defer { if budgetRequest == request { isRefreshingBudget = false } }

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
            guard !Task.isCancelled, request == budgetRequest, generation == ascCredentialGeneration,
                  preferences.showComputeBudget, preferences.useAppStoreConnect,
                  settings.computeBudgetResetDay == preferences.computeBudgetResetDay,
                  settings.computeBudgetHours == preferences.computeBudgetHours,
                  settings.computeRatio == preferences.computeRatio,
                  settings.computeCalibrationAnchor == preferences.computeCalibrationAnchor else { return }
            computeBudget = result.snapshot
            try? eventBus.writeComputeUsageCache(result.updatedCache)
            persistSnapshot()
        }
    }

    /// Retire expired cycles even with an empty cache. Keep legacy totals until they can be rebuilt.
    func recalculateBudgetOnLaunchIfNeeded(now: Date = Date()) {
        guard let existing = computeBudget else { return }
        let cycle = ComputeCycleWindow.current(resetDay: preferences.computeBudgetResetDay, now: now)
        guard existing.cycleStart != cycle.start ||
                (existing.dailyBreakdown.isEmpty && existing.totalRuns > 0 && !eventBus.readComputeUsageCache().isEmpty)
        else { return }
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
        let cycle = ComputeCycleWindow.current(resetDay: preferences.computeBudgetResetDay, now: now)
        let updated = ComputeBudgetSnapshot.aggregate(
            records: Array(cached.values),
            cycle: cycle,
            budgetHours: preferences.computeBudgetHours,
            computeRatio: preferences.computeRatio,
            calibrationAnchor: preferences.computeCalibrationAnchor,
            updatedAt: now
        )
        computeBudget = updated
        persistSnapshot()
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
        if let budget = computeBudget, budget.cycleStart == cycle.start, budget.wallSeconds > 0 {
            wallNow = budget.wallSeconds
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
