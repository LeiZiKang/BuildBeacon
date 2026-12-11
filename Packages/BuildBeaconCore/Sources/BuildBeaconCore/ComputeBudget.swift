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

/// Billing cycle boundaries derived from the user's monthly reset day (1...31).
public struct ComputeCycleWindow: Equatable, Sendable {
    public let start: Date
    public let nextReset: Date

    public static func current(
        resetDay: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ComputeCycleWindow {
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

/// Cached immutable compute duration for one completed Xcode Cloud build run.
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

/// Aggregated compute usage for a single Xcode Cloud project within the active billing cycle.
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

/// Estimated monthly Xcode Cloud compute-hour usage aggregated from official App Store Connect API data.
public struct ComputeBudgetSnapshot: Codable, Equatable, Hashable, Sendable {
    public let updatedAt: Date
    public let cycleStart: Date
    public let nextReset: Date
    public let budgetHours: Int
    public let usedSeconds: Double
    public let totalRuns: Int
    public let projectBreakdown: [ProjectComputeUsage]
    public let isEstimated: Bool

    public static let ascUsageWebURL = URL(string: "https://appstoreconnect.apple.com/access/xcode-cloud/usage")!

    public init(
        updatedAt: Date = Date(),
        cycleStart: Date,
        nextReset: Date,
        budgetHours: Int,
        usedSeconds: Double,
        totalRuns: Int,
        projectBreakdown: [ProjectComputeUsage] = [],
        isEstimated: Bool = true
    ) {
        self.updatedAt = updatedAt
        self.cycleStart = cycleStart
        self.nextReset = nextReset
        self.budgetHours = max(1, budgetHours)
        self.usedSeconds = max(0, usedSeconds)
        self.totalRuns = max(0, totalRuns)
        self.projectBreakdown = projectBreakdown
        self.isEstimated = isEstimated
    }

    public var budgetSeconds: Double {
        Double(budgetHours) * 3600.0
    }

    public var remainingSeconds: Double {
        max(0, budgetSeconds - usedSeconds)
    }

    public var usedFraction: Double {
        guard budgetSeconds > 0 else { return 0 }
        return min(1.0, usedSeconds / budgetSeconds)
    }

    public var percentUsed: Int {
        guard budgetSeconds > 0 else { return 0 }
        return Int(((usedSeconds / budgetSeconds) * 100.0).rounded())
    }

    public var tier: ComputeBudgetTier {
        let ratio = usedSeconds / budgetSeconds
        if ratio >= 0.90 { return .critical }
        if ratio >= 0.70 { return .warning }
        return .normal
    }

    public var formattedUsed: String {
        Self.formatHoursMinutes(usedSeconds)
    }

    public var formattedRemaining: String {
        Self.formatHoursMinutes(remainingSeconds)
    }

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
        if hours > 0 && mins > 0 {
            return "\(hours)h \(mins)m"
        }
        if hours > 0 {
            return "\(hours)h"
        }
        return "\(mins)m"
    }

    /// Aggregates cycle records into a sorted snapshot.
    public static func aggregate(
        records: [CachedRunComputeUsage],
        cycle: ComputeCycleWindow,
        budgetHours: Int,
        updatedAt: Date = Date()
    ) -> ComputeBudgetSnapshot {
        let inCycle = records.filter { $0.startedAt >= cycle.start && $0.startedAt < cycle.nextReset }
        let totalSeconds = inCycle.reduce(0.0) { $0 + max(0, $1.computeSeconds) }

        let byProject = Dictionary(grouping: inCycle, by: \.projectID)
        let breakdown: [ProjectComputeUsage] = byProject.compactMap { projectID, items in
            guard let first = items.first else { return nil }
            let sum = items.reduce(0.0) { $0 + max(0, $1.computeSeconds) }
            return ProjectComputeUsage(
                projectID: projectID,
                projectName: first.projectName,
                computeSeconds: sum,
                runCount: items.count
            )
        }
        .sorted { lhs, rhs in
            if lhs.computeSeconds != rhs.computeSeconds {
                return lhs.computeSeconds > rhs.computeSeconds
            }
            return lhs.projectName.localizedCaseInsensitiveCompare(rhs.projectName) == .orderedAscending
        }

        return ComputeBudgetSnapshot(
            updatedAt: updatedAt,
            cycleStart: cycle.start,
            nextReset: cycle.nextReset,
            budgetHours: budgetHours,
            usedSeconds: totalSeconds,
            totalRuns: inCycle.count,
            projectBreakdown: breakdown,
            isEstimated: true
        )
    }
}
