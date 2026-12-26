import Foundation

/// Standard Xcode Cloud monthly compute-hour plan tiers.
public enum ComputeBudgetPlan: Int, CaseIterable, Identifiable, Codable, Sendable {
    case free25 = 25
    case tier100 = 100
    case tier250 = 250
    case tier1000 = 1000
    case tier10000 = 10000

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .free25: return "25 hours / month (Free)"
        case .tier100: return "100 hours / month"
        case .tier250: return "250 hours / month"
        case .tier1000: return "1,000 hours / month"
        case .tier10000: return "10,000 hours / month"
        }
    }
}

/// Severity band for coloring the compact compute budget bar.
public enum ComputeBudgetTier: String, Codable, Equatable, Sendable {
    case normal
    case warning
    case critical
}

/// Optional user-supplied anchor from App Store Connect's Usage page used to calibrate wall-clock estimates.
public struct ComputeCalibrationAnchor: Codable, Equatable, Hashable, Sendable {
    public let cycleStart: Date
    public let billedSeconds: Double
    public let wallSecondsAtCalibration: Double
    public let calibratedAt: Date

    public init(
        cycleStart: Date,
        billedSeconds: Double,
        wallSecondsAtCalibration: Double,
        calibratedAt: Date = Date()
    ) {
        self.cycleStart = cycleStart
        self.billedSeconds = max(0, billedSeconds)
        self.wallSecondsAtCalibration = max(0, wallSecondsAtCalibration)
        self.calibratedAt = calibratedAt
    }
}

/// Billing cycle boundaries derived from the user's monthly reset day (1...31).
public struct ComputeCycleWindow: Equatable, Sendable {
    public let start: Date
    public let nextReset: Date

    public static func current(
        resetDay: Int,
        now: Date = Date(),
        calendar userCalendar: Calendar = .current
    ) -> ComputeCycleWindow {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = userCalendar.timeZone
        let clampedDay = max(1, min(resetDay, 31))
        let nowComponents = calendar.dateComponents([.year, .month, .day], from: now)
        let year = nowComponents.year ?? 2026
        let month = nowComponents.month ?? 1

        let thisMonthReset = clampedDate(year: year, month: month, day: clampedDay, calendar: calendar)
        if now >= thisMonthReset {
            let nextMonthDate = calendar.date(byAdding: .month, value: 1, to: startOfMonth(year: year, month: month, calendar: calendar)) ?? now
            let nextComps = calendar.dateComponents([.year, .month], from: nextMonthDate)
            let nextReset = clampedDate(year: nextComps.year ?? year, month: nextComps.month ?? month, day: clampedDay, calendar: calendar)
            return ComputeCycleWindow(start: thisMonthReset, nextReset: nextReset)
        } else {
            let prevMonthDate = calendar.date(byAdding: .month, value: -1, to: startOfMonth(year: year, month: month, calendar: calendar)) ?? now
            let prevComps = calendar.dateComponents([.year, .month], from: prevMonthDate)
            let prevStart = clampedDate(year: prevComps.year ?? year, month: prevComps.month ?? month, day: clampedDay, calendar: calendar)
            return ComputeCycleWindow(start: prevStart, nextReset: thisMonthReset)
        }
    }

    private static func startOfMonth(year: Int, month: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
    }

    private static func clampedDate(year: Int, month: Int, day: Int, calendar: Calendar) -> Date {
        let first = startOfMonth(year: year, month: month, calendar: calendar)
        let maxDay = calendar.range(of: .day, in: .month, for: first)?.count ?? 28
        return calendar.date(from: DateComponents(year: year, month: month, day: min(day, maxDay))) ?? first
    }
}

/// Cached immutable wall-clock action duration for one completed Xcode Cloud build run.
public struct CachedRunComputeUsage: Codable, Equatable, Sendable {
    public let runID: String
    public let projectID: String
    public let projectName: String
    public let startedAt: Date
    public let computeSeconds: Double
    public let usedActionBreakdown: Bool

    public init(
        runID: String,
        projectID: String,
        projectName: String,
        startedAt: Date,
        computeSeconds: Double,
        usedActionBreakdown: Bool
    ) {
        self.runID = runID
        self.projectID = projectID
        self.projectName = projectName
        self.startedAt = startedAt
        self.computeSeconds = computeSeconds
        self.usedActionBreakdown = usedActionBreakdown
    }
}

/// Aggregated estimated compute usage for a single Xcode Cloud project within the active cycle.
public struct ProjectComputeUsage: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: String { projectID }
    public let projectID: String
    public let projectName: String
    public let computeSeconds: Double
    public let runCount: Int

    public init(projectID: String, projectName: String, computeSeconds: Double, runCount: Int) {
        self.projectID = projectID
        self.projectName = projectName
        self.computeSeconds = computeSeconds
        self.runCount = runCount
    }

    public var formattedDuration: String {
        ComputeBudgetSnapshot.formatHoursMinutes(computeSeconds)
    }
}

/// Single day bucket for the compact daily activity chart inside the Compute Budget popover.
public struct DailyComputeUsage: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let date: Date
    public let computeSeconds: Double
    public let runCount: Int

    public init(id: String, date: Date, computeSeconds: Double, runCount: Int) {
        self.id = id
        self.date = date
        self.computeSeconds = computeSeconds
        self.runCount = runCount
    }
}

/// Estimated monthly Xcode Cloud compute-hour usage aggregated from official App Store Connect API data.
public struct ComputeBudgetSnapshot: Codable, Equatable, Hashable, Sendable {
    /// Typical ratio of Apple-billed compute minutes to total action wall-clock time (excluding VM boot & upload wait).
    public static let defaultComputeRatio: Double = 0.28
    public static let ascUsageWebURL = URL(string: "https://appstoreconnect.apple.com/access/ci/usage")!

    public let updatedAt: Date
    public let cycleStart: Date
    public let nextReset: Date
    public let budgetHours: Int
    public let usedSeconds: Double
    public let wallSeconds: Double
    public let computeRatio: Double
    public let isCalibrated: Bool
    public let totalRuns: Int
    public let projectBreakdown: [ProjectComputeUsage]
    public let dailyBreakdown: [DailyComputeUsage]
    public let isEstimated: Bool

    public init(
        updatedAt: Date = Date(),
        cycleStart: Date,
        nextReset: Date,
        budgetHours: Int,
        usedSeconds: Double,
        wallSeconds: Double? = nil,
        computeRatio: Double = ComputeBudgetSnapshot.defaultComputeRatio,
        isCalibrated: Bool = false,
        totalRuns: Int,
        projectBreakdown: [ProjectComputeUsage] = [],
        dailyBreakdown: [DailyComputeUsage] = [],
        isEstimated: Bool = true
    ) {
        self.updatedAt = updatedAt
        self.cycleStart = cycleStart
        self.nextReset = nextReset
        self.budgetHours = max(1, budgetHours)
        self.usedSeconds = max(0, usedSeconds)
        self.wallSeconds = max(0, wallSeconds ?? usedSeconds)
        self.computeRatio = min(1.0, max(0.10, computeRatio))
        self.isCalibrated = isCalibrated
        self.totalRuns = max(0, totalRuns)
        self.projectBreakdown = projectBreakdown
        self.dailyBreakdown = dailyBreakdown
        self.isEstimated = isEstimated
    }

    private enum CodingKeys: String, CodingKey {
        case updatedAt, cycleStart, nextReset, budgetHours, usedSeconds, wallSeconds, computeRatio, isCalibrated, totalRuns, projectBreakdown, dailyBreakdown, isEstimated
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        cycleStart = try c.decode(Date.self, forKey: .cycleStart)
        nextReset = try c.decode(Date.self, forKey: .nextReset)
        budgetHours = max(1, try c.decode(Int.self, forKey: .budgetHours))
        usedSeconds = max(0, try c.decode(Double.self, forKey: .usedSeconds))
        wallSeconds = max(0, try c.decodeIfPresent(Double.self, forKey: .wallSeconds) ?? usedSeconds)
        computeRatio = min(1.0, max(0.10, try c.decodeIfPresent(Double.self, forKey: .computeRatio) ?? Self.defaultComputeRatio))
        isCalibrated = try c.decodeIfPresent(Bool.self, forKey: .isCalibrated) ?? false
        totalRuns = max(0, try c.decode(Int.self, forKey: .totalRuns))
        projectBreakdown = try c.decodeIfPresent([ProjectComputeUsage].self, forKey: .projectBreakdown) ?? []
        dailyBreakdown = try c.decodeIfPresent([DailyComputeUsage].self, forKey: .dailyBreakdown) ?? []
        isEstimated = try c.decodeIfPresent(Bool.self, forKey: .isEstimated) ?? true
    }

    public var budgetSeconds: Double { Double(budgetHours) * 3600.0 }
    public var remainingSeconds: Double { max(0, budgetSeconds - usedSeconds) }
    public var usedFraction: Double { budgetSeconds > 0 ? min(1.0, usedSeconds / budgetSeconds) : 0 }
    public var percentUsed: Int { budgetSeconds > 0 ? Int(((usedSeconds / budgetSeconds) * 100.0).rounded()) : 0 }

    public var tier: ComputeBudgetTier {
        let ratio = usedSeconds / budgetSeconds
        if ratio >= 0.90 { return .critical }
        if ratio >= 0.70 { return .warning }
        return .normal
    }

    public var formattedUsed: String { Self.formatHoursMinutes(usedSeconds) }
    public var formattedWall: String { Self.formatHoursMinutes(wallSeconds) }
    public var formattedRemaining: String { Self.formatHoursMinutes(remainingSeconds) }

    public func formattedResetDate(
        timeZone: TimeZone = .current,
        locale: Locale = Locale(identifier: "en_US_POSIX")
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "MMM d"
        return formatter.string(from: nextReset)
    }

    public static func formatHoursMinutes(_ seconds: Double) -> String {
        let totalMinutes = Int((max(0, seconds) / 60.0).rounded())
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 && mins > 0 { return "\(hours)h \(mins)m" }
        if hours > 0 { return "\(hours)h" }
        return "\(mins)m"
    }

    /// Parses user calibration strings such as `"5h 22m"`, `"5.4"`, `"5:22"`, or `"322m"` into seconds.
    public static func parseDurationInput(_ raw: String) -> Double? {
        guard let seconds = parseSeconds(raw), seconds.isFinite, seconds < Double(Int.max) else { return nil }
        return seconds
    }

    private static func parseSeconds(_ raw: String) -> Double? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty else { return nil }

        // "5:22" -> 5h 22m
        if cleaned.contains(":") {
            let parts = cleaned.split(separator: ":", omittingEmptySubsequences: false)
            if parts.count == 2, let h = Double(parts[0]), let m = Double(parts[1]), h >= 0, m >= 0, m < 60 {
                return h * 3600 + m * 60
            }
            return nil
        }

        // "5h 22m", "5h", "22m"
        let pattern = #"^(?:(\d+(?:\.\d+)?)\s*h)?\s*(?:(\d+(?:\.\d+)?)\s*m)?$"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)),
           (match.range(at: 1).location != NSNotFound || match.range(at: 2).location != NSNotFound) {
            var total = 0.0
            if let r1 = Range(match.range(at: 1), in: cleaned), let h = Double(cleaned[r1]) {
                total += h * 3600
            }
            if let r2 = Range(match.range(at: 2), in: cleaned), let m = Double(cleaned[r2]) {
                total += m * 60
            }
            return total
        }

        // Plain decimal hours like "5.4"
        if let hours = Double(cleaned), hours >= 0 {
            return hours * 3600
        }
        return nil
    }

    /// Aggregates cycle records into a calibrated estimated compute snapshot with project and daily charts.
    public static func aggregate(
        records: [CachedRunComputeUsage],
        cycle: ComputeCycleWindow,
        budgetHours: Int,
        computeRatio: Double = ComputeBudgetSnapshot.defaultComputeRatio,
        calibrationAnchor: ComputeCalibrationAnchor? = nil,
        updatedAt: Date = Date(),
        calendar: Calendar = .current
    ) -> ComputeBudgetSnapshot {
        let inCycle = records.filter { $0.startedAt >= cycle.start && $0.startedAt < cycle.nextReset }
        let rawWallSeconds = inCycle.reduce(0.0) { $0 + max(0, $1.computeSeconds) }
        let ratio = min(1.0, max(0.10, computeRatio))

        let usedSeconds: Double
        let calibrated: Bool
        if let anchor = calibrationAnchor, abs(anchor.cycleStart.timeIntervalSince(cycle.start)) < 43_200 {
            let deltaWall = anchor.wallSecondsAtCalibration == 0
                ? inCycle.lazy.filter { $0.startedAt > anchor.calibratedAt }.reduce(0.0) { $0 + max(0, $1.computeSeconds) }
                : max(0, rawWallSeconds - anchor.wallSecondsAtCalibration)
            usedSeconds = anchor.billedSeconds + deltaWall * ratio
            calibrated = true
        } else {
            usedSeconds = rawWallSeconds * ratio
            calibrated = false
        }

        let scale = rawWallSeconds > 0 ? (usedSeconds / rawWallSeconds) : ratio

        let byProject = Dictionary(grouping: inCycle, by: \.projectID)
        let breakdown: [ProjectComputeUsage] = byProject.compactMap { projectID, items in
            guard let first = items.first else { return nil }
            let sum = items.reduce(0.0) { $0 + max(0, $1.computeSeconds) } * scale
            return ProjectComputeUsage(
                projectID: projectID,
                projectName: first.projectName,
                computeSeconds: sum,
                runCount: items.count
            )
        }
        .sorted { lhs, rhs in
            if lhs.computeSeconds != rhs.computeSeconds { return lhs.computeSeconds > rhs.computeSeconds }
            return lhs.projectName.localizedCaseInsensitiveCompare(rhs.projectName) == .orderedAscending
        }

        let daily = buildDailyBuckets(
            records: inCycle,
            cycleStart: cycle.start,
            upTo: min(updatedAt, cycle.nextReset.addingTimeInterval(-1)),
            scale: scale,
            calendar: calendar
        )

        return ComputeBudgetSnapshot(
            updatedAt: updatedAt,
            cycleStart: cycle.start,
            nextReset: cycle.nextReset,
            budgetHours: budgetHours,
            usedSeconds: usedSeconds,
            wallSeconds: rawWallSeconds,
            computeRatio: ratio,
            isCalibrated: calibrated,
            totalRuns: inCycle.count,
            projectBreakdown: breakdown,
            dailyBreakdown: daily,
            isEstimated: true
        )
    }

    private static func buildDailyBuckets(
        records: [CachedRunComputeUsage],
        cycleStart: Date,
        upTo endDate: Date,
        scale: Double,
        calendar: Calendar
    ) -> [DailyComputeUsage] {
        let startDay = calendar.startOfDay(for: cycleStart)
        let lastDay = calendar.startOfDay(for: max(cycleStart, endDate))
        let grouped = Dictionary(grouping: records) { calendar.startOfDay(for: $0.startedAt) }

        let idFmt = DateFormatter()
        idFmt.calendar = Calendar(identifier: .gregorian)
        idFmt.locale = Locale(identifier: "en_US_POSIX")
        idFmt.timeZone = calendar.timeZone
        idFmt.dateFormat = "yyyy-MM-dd"

        var buckets: [DailyComputeUsage] = []
        var cursor = startDay
        var guardDays = 0
        while cursor <= lastDay && guardDays < 35 {
            let items = grouped[cursor] ?? []
            let secs = items.reduce(0.0) { $0 + max(0, $1.computeSeconds) } * scale
            buckets.append(DailyComputeUsage(id: idFmt.string(from: cursor), date: cursor, computeSeconds: secs, runCount: items.count))
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            guardDays += 1
        }
        return buckets
    }
}
