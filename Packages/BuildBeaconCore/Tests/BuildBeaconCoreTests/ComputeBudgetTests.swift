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

        let dec11 = makeUTCDate(2026, 12, 11)
        let window1 = ComputeCycleWindow.current(resetDay: 27, now: dec11, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window1.start), DateComponents(year: 2026, month: 11, day: 27))
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window1.nextReset), DateComponents(year: 2026, month: 12, day: 27))

        let dec28 = makeUTCDate(2026, 12, 28)
        let window2 = ComputeCycleWindow.current(resetDay: 27, now: dec28, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window2.start), DateComponents(year: 2026, month: 12, day: 27))
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window2.nextReset), DateComponents(year: 2027, month: 1, day: 27))

        let feb15 = makeUTCDate(2026, 2, 15)
        let window3 = ComputeCycleWindow.current(resetDay: 31, now: feb15, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: window3.nextReset), DateComponents(year: 2026, month: 2, day: 28))
    }

    func testSnapshotAggregationAppliesComputeRatioCalibrationAndDailyBuckets() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = makeUTCDate(2026, 12, 11)
        let cycle = ComputeCycleWindow.current(resetDay: 27, now: now, calendar: cal)

        let records = [
            CachedRunComputeUsage(runID: "r1", projectID: "p1", projectName: "Kestrel", startedAt: makeUTCDate(2026, 12, 2), computeSeconds: 36_000, usedActionBreakdown: true), // 10h wall
            CachedRunComputeUsage(runID: "r2", projectID: "p1", projectName: "Kestrel", startedAt: makeUTCDate(2026, 12, 5), computeSeconds: 18_000, usedActionBreakdown: true), // 5h wall
            CachedRunComputeUsage(runID: "r3", projectID: "p2", projectName: "Loom", startedAt: makeUTCDate(2026, 12, 8), computeSeconds: 18_000, usedActionBreakdown: true),    // 5h wall
            CachedRunComputeUsage(runID: "r-old", projectID: "p2", projectName: "Loom", startedAt: makeUTCDate(2026, 11, 20), computeSeconds: 7_200, usedActionBreakdown: true)
        ]

        // Default 0.28 ratio on 20h wall -> 5.6h = 5h 36m (22%)
        let estimated = ComputeBudgetSnapshot.aggregate(
            records: records,
            cycle: cycle,
            budgetHours: 25,
            computeRatio: 0.28,
            updatedAt: now,
            calendar: cal
        )
        XCTAssertEqual(estimated.totalRuns, 3)
        XCTAssertEqual(estimated.formattedWall, "20h")
        XCTAssertEqual(estimated.formattedUsed, "5h 36m")
        XCTAssertEqual(estimated.percentUsed, 22)
        XCTAssertFalse(estimated.isCalibrated)
        XCTAssertFalse(estimated.dailyBreakdown.isEmpty)

        // Calibrated anchor at 5h 22m (19320s) for 20h wall -> exact 5h 22m (21%)
        let anchor = ComputeCalibrationAnchor(
            cycleStart: cycle.start,
            billedSeconds: 19_320,
            wallSecondsAtCalibration: 72_000,
            calibratedAt: now
        )
        let calibrated = ComputeBudgetSnapshot.aggregate(
            records: records,
            cycle: cycle,
            budgetHours: 25,
            computeRatio: 19_320.0 / 72_000.0,
            calibrationAnchor: anchor,
            updatedAt: now,
            calendar: cal
        )
        XCTAssertTrue(calibrated.isCalibrated)
        XCTAssertEqual(calibrated.formattedUsed, "5h 22m")
        XCTAssertEqual(calibrated.formattedRemaining, "19h 38m")
        XCTAssertEqual(calibrated.percentUsed, 21)
    }

    func testDurationInputParserHandlesCommonFormats() {
        XCTAssertEqual(ComputeBudgetSnapshot.parseDurationInput("5h 22m"), 19_320)
        XCTAssertEqual(ComputeBudgetSnapshot.parseDurationInput("5:22"), 19_320)
        XCTAssertEqual(ComputeBudgetSnapshot.parseDurationInput("322m"), 19_320)
        XCTAssertEqual(ComputeBudgetSnapshot.parseDurationInput("5.5"), 19_800)
        XCTAssertNil(ComputeBudgetSnapshot.parseDurationInput("invalid"))
        XCTAssertNil(ComputeBudgetSnapshot.parseDurationInput(""))
    }

    func testLegacyMonitorPreferencesDefaultsBudgetSettings() throws {
        let json = #"{"useAppStoreConnect":true,"displayMode":"dockOnly"}"#
        let prefs = try JSONDecoder().decode(MonitorPreferences.self, from: Data(json.utf8))
        XCTAssertTrue(prefs.showComputeBudget)
        XCTAssertEqual(prefs.computeBudgetHours, 25)
        XCTAssertEqual(prefs.computeBudgetResetDay, 1)
        XCTAssertEqual(prefs.computeRatio, ComputeBudgetSnapshot.defaultComputeRatio, accuracy: 0.001)
        XCTAssertNil(prefs.computeCalibrationAnchor)
    }
}
