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

        let batch = try await ProviderBatch.collect(products, id: { $0.id }) { [self] product in
            do {
                return try await fetchProjectBuildRuns(
                    credentials: credentials, productID: product.id, productName: product.name,
                    limit: maxRunsPerProduct, now: now
                )
            } catch ASCClientError.httpError(404, _) {
                throw ProviderBatch.Disappeared()
            }
        }
        for error in batch.failures.values {
            switch error {
            case ASCClientError.httpError(401, _): throw error
            case ASCClientError.httpError, is URLError: continue
            default: throw error
            }
        }
        let runsInCycle = try batch.values().filter {
            $0.effectiveStartDate >= cycle.start && $0.effectiveStartDate < cycle.nextReset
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
                        return Self.usage(for: run, actionSeconds: actionSeconds, now: now)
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
            if run.state.isActive {
                cycleRecords.append(Self.usage(for: run, actionSeconds: nil, now: now))
            } else if var cached = cache[run.id] {
                // Older fallback estimates may include the entire queue wait.
                if run.startedAt == nil, !cached.usedActionBreakdown, cached.computeSeconds > 0 {
                    cached = Self.usage(for: run, actionSeconds: nil, now: now)
                    cache[run.id] = cached
                }
                cycleRecords.append(cached)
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

    private static func usage(for run: CloudBuildRun, actionSeconds: Double?, now: Date) -> CachedRunComputeUsage {
        let fallback = run.startedAt == nil ? 0 : run.duration(now: now) ?? 0
        return CachedRunComputeUsage(
            runID: run.id, projectID: run.projectID, projectName: run.projectName,
            startedAt: run.effectiveStartDate, computeSeconds: max(0, actionSeconds ?? fallback),
            usedActionBreakdown: actionSeconds != nil
        )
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
