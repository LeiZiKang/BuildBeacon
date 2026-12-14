import Foundation

extension ASCClient {
    /// Estimates monthly Xcode Cloud compute hours for the active billing cycle by summing per-action
    /// durations across all accessible `ciProducts`. Completed runs are cached in `existingCache` so
    /// each completed run's `/actions` endpoint is fetched at most once.
    public func fetchCycleComputeUsage(
        credentials: ASCCredentials,
        budgetHours: Int,
        resetDay: Int,
        computeRatio: Double = ComputeBudgetSnapshot.defaultComputeRatio,
        calibrationAnchor: ComputeCalibrationAnchor? = nil,
        existingCache: [String: CachedRunComputeUsage],
        maxRunsPerProduct: Int = 60,
        now: Date = Date()
    ) async throws -> (snapshot: ComputeBudgetSnapshot, updatedCache: [String: CachedRunComputeUsage]) {
        let cycle = ComputeCycleWindow.current(resetDay: resetDay, now: now)
        let token = try ASCJWTGenerator.makeToken(credentials: credentials, now: now)
        let products = try await fetchDiscoveredProducts(credentials: credentials, now: now)
        guard !products.isEmpty else {
            let empty = ComputeBudgetSnapshot.aggregate(records: [], cycle: cycle, budgetHours: budgetHours, updatedAt: now)
            return (empty, [:])
        }

        let runsInCycle = try await withThrowingTaskGroup(of: [CloudBuildRun].self) { group in
            for product in products {
                group.addTask { [self] in
                    let runs: [CloudBuildRun]
                    do {
                        runs = try await self.fetchProjectBuildRuns(
                            credentials: credentials,
                            productID: product.id,
                            productName: product.name,
                            limit: maxRunsPerProduct,
                            now: now
                        )
                    } catch ASCClientError.httpError(404, _) {
                        return []
                    }
                    return runs.filter { $0.effectiveStartDate >= cycle.start && $0.effectiveStartDate < cycle.nextReset }
                }
            }
            var all: [CloudBuildRun] = []
            for try await batch in group {
                all.append(contentsOf: batch)
            }
            return all
        }

        let valid = Set(products.map(\.id))
        var cache = existingCache.filter { valid.contains($0.value.projectID) }
        let completedUncached = runsInCycle.filter { !$0.state.isActive && cache[$0.id] == nil }

        // Fetch per-action compute durations in bounded batches so we stay polite to ASC rate limits.
        let batchSize = 8
        for startIdx in stride(from: 0, to: completedUncached.count, by: batchSize) {
            try Task.checkCancellation()
            let slice = completedUncached[startIdx..<min(startIdx + batchSize, completedUncached.count)]
            let resolvedBatch = await withTaskGroup(of: CachedRunComputeUsage.self) { group in
                for run in slice {
                    group.addTask { [self] in
                        let actionSeconds = await self.fetchTotalActionSeconds(runID: run.id, token: token)
                        let fallback = run.duration(now: now) ?? 0
                        let seconds = actionSeconds ?? fallback
                        return CachedRunComputeUsage(
                            runID: run.id,
                            projectID: run.projectID,
                            projectName: run.projectName,
                            startedAt: run.effectiveStartDate,
                            computeSeconds: max(0, seconds),
                            usedActionBreakdown: actionSeconds != nil
                        )
                    }
                }
                var items: [CachedRunComputeUsage] = []
                for await item in group {
                    items.append(item)
                }
                return items
            }
            for item in resolvedBatch {
                cache[item.runID] = item
            }
        }

        // Prune cache entries older than 65 days so usage-cache.json stays tiny.
        let cutoff = now.addingTimeInterval(-65 * 86_400)
        cache = cache.filter { $0.value.startedAt >= cutoff }

        var cycleRecords: [CachedRunComputeUsage] = []
        var seenRunIDs = Set<String>()
        for run in runsInCycle {
            guard seenRunIDs.insert(run.id).inserted else { continue }
            if let cached = cache[run.id] {
                cycleRecords.append(cached)
            } else if run.state.isActive {
                let elapsed = run.duration(now: now) ?? 0
                cycleRecords.append(
                    CachedRunComputeUsage(
                        runID: run.id,
                        projectID: run.projectID,
                        projectName: run.projectName,
                        startedAt: run.effectiveStartDate,
                        computeSeconds: max(0, elapsed),
                        usedActionBreakdown: false
                    )
                )
            }
        }
        // Include any cached runs from the current cycle that aged beyond maxRunsPerProduct.
        for (id, entry) in cache where !seenRunIDs.contains(id) && entry.startedAt >= cycle.start && entry.startedAt < cycle.nextReset {
            cycleRecords.append(entry)
        }

        let snapshot = ComputeBudgetSnapshot.aggregate(
            records: cycleRecords,
            cycle: cycle,
            budgetHours: budgetHours,
            computeRatio: computeRatio,
            calibrationAnchor: calibrationAnchor,
            updatedAt: now
        )
        return (snapshot, cache)
    }

    private func fetchTotalActionSeconds(runID: String, token: String) async -> Double? {
        let url = baseURL
            .appending(path: "ciBuildRuns/\(runID)/actions")
            .appending(queryItems: [URLQueryItem(name: "limit", value: "50")])
        guard let data = try? await get(url: url, token: token),
              let actions = try? Self.decodeBuildActionDetails(from: data) else {
            return nil
        }
        let durations = actions.compactMap { action -> Double? in
            guard let start = action.startedAt, let end = action.finishedAt else { return nil }
            let delta = end.timeIntervalSince(start)
            return delta > 0 ? delta : nil
        }
        guard !durations.isEmpty else { return nil }
        return durations.reduce(0, +)
    }
}
