import Foundation
import XCTest
@testable import BuildBeaconCore

final class ComputeBudgetTests: XCTestCase {
    private func makeUTCDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testCycleWindowComputesCurrentCycleBeforeAndAfterResetDay() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        // Dec 11 with resetDay 27 -> cycle started Nov 27, resets Dec 27.
        let dec11 = makeUTCDate(2026, 12, 11)
        let window1 = ComputeCycleWindow.current(resetDay: 27, now: dec11, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window1.start), DateComponents(year: 2026, month: 11, day: 27))
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window1.nextReset), DateComponents(year: 2026, month: 12, day: 27))

        // Dec 28 with resetDay 27 -> cycle started Dec 27, resets Jan 27 2027.
        let dec28 = makeUTCDate(2026, 12, 28)
        let window2 = ComputeCycleWindow.current(resetDay: 27, now: dec28, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window2.start), DateComponents(year: 2026, month: 12, day: 27))
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window2.nextReset), DateComponents(year: 2027, month: 1, day: 27))

        // Feb 15 with resetDay 31 -> clamps Feb reset safely to Feb 28.
        let feb15 = makeUTCDate(2026, 2, 15)
        let window3 = ComputeCycleWindow.current(resetDay: 31, now: feb15, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window3.nextReset), DateComponents(year: 2026, month: 2, day: 28))
    }

    func testSnapshotAggregationComputesPercentRemainingAndProjectBreakdown() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = makeUTCDate(2026, 12, 11)
        let cycle = ComputeCycleWindow.current(resetDay: 27, now: now, calendar: cal)

        let records = [
            CachedRunComputeUsage(runID: "r1", projectID: "p1", projectName: "Kestrel", startedAt: makeUTCDate(2026, 12, 2), computeSeconds: 10_800, usedActionBreakdown: true), // 3h
            CachedRunComputeUsage(runID: "r2", projectID: "p1", projectName: "Kestrel", startedAt: makeUTCDate(2026, 12, 5), computeSeconds: 3_600, usedActionBreakdown: true),  // 1h
            CachedRunComputeUsage(runID: "r3", projectID: "p2", projectName: "Loom", startedAt: makeUTCDate(2026, 12, 8), computeSeconds: 4_200, usedActionBreakdown: true),     // 1h 10m
            // Outside cycle (before Nov 27) should be ignored:
            CachedRunComputeUsage(runID: "r-old", projectID: "p2", projectName: "Loom", startedAt: makeUTCDate(2026, 11, 20), computeSeconds: 7_200, usedActionBreakdown: true)
        ]

        let snapshot = ComputeBudgetSnapshot.aggregate(records: records, cycle: cycle, budgetHours: 25, updatedAt: now)
        XCTAssertEqual(snapshot.totalRuns, 3)
        XCTAssertEqual(snapshot.formattedUsed, "5h 10m")
        XCTAssertEqual(snapshot.formattedRemaining, "19h 50m")
        XCTAssertEqual(snapshot.percentUsed, 21)
        XCTAssertEqual(snapshot.tier, .normal)
        XCTAssertEqual(snapshot.projectBreakdown.count, 2)
        XCTAssertEqual(snapshot.projectBreakdown[0].projectName, "Kestrel")
        XCTAssertEqual(snapshot.projectBreakdown[0].runCount, 2)
        XCTAssertEqual(snapshot.projectBreakdown[0].formattedDuration, "4h")
    }

    func testLegacyMonitorPreferencesDefaultsBudgetSettings() throws {
        let json = #"{"useAppStoreConnect":true,"displayMode":"dockOnly"}"#
        let prefs = try JSONDecoder().decode(MonitorPreferences.self, from: Data(json.utf8))
        XCTAssertTrue(prefs.showComputeBudget)
        XCTAssertEqual(prefs.computeBudgetHours, 25)
        XCTAssertEqual(prefs.computeBudgetResetDay, 1)
    }
}
