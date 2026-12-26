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

    func testResetUsesGregorianMonthsInLocalTimeAndExcludesNextReset() throws {
        var calendar = Calendar(identifier: .islamicCivil)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let cycle = ComputeCycleWindow.current(resetDay: 9, now: makeUTCDate(2026, 3, 15), calendar: calendar)
        XCTAssertEqual(cycle.start, makeUTCDate(2026, 3, 9, 7))
        XCTAssertEqual(cycle.nextReset, makeUTCDate(2026, 4, 9, 7))
        let previousDay = ComputeCalibrationAnchor(cycleStart: makeUTCDate(2026, 3, 8, 8),
                                                   billedSeconds: 100, wallSecondsAtCalibration: 0)
        let snapshot = ComputeBudgetSnapshot.aggregate(records: [], cycle: cycle, budgetHours: 25,
            calibrationAnchor: previousDay, updatedAt: cycle.nextReset, calendar: calendar)
        XCTAssertFalse(snapshot.isCalibrated)
        XCTAssertEqual(snapshot.dailyBreakdown.count, 31)
        XCTAssertEqual(snapshot.dailyBreakdown.last?.id, "2026-04-08")
    }

    func testCalibrationBeforeBackfillCountsOnlyRunsStartedAfterAnchor() {
        let now = makeUTCDate(2026, 12, 12)
        let cycle = ComputeCycleWindow.current(resetDay: 1, now: now)
        let anchor = ComputeCalibrationAnchor(cycleStart: cycle.start, billedSeconds: 100,
                                              wallSecondsAtCalibration: 0, calibratedAt: now)
        let records = [-1.0, 0, 1].map {
            CachedRunComputeUsage(runID: "\($0)", projectID: "p", projectName: "Atlas",
                                  startedAt: now.addingTimeInterval($0), computeSeconds: 60, usedActionBreakdown: true)
        }
        let snapshot = ComputeBudgetSnapshot.aggregate(records: records, cycle: cycle, budgetHours: 25,
            computeRatio: 0.5, calibrationAnchor: anchor, updatedAt: now.addingTimeInterval(90))
        XCTAssertEqual(snapshot.wallSeconds, 180)
        XCTAssertEqual(snapshot.usedSeconds, 130)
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

    @MainActor
    func testStoreInitAutoUpgradesLegacyBudgetSnapshotWithoutDailyBreakdown() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("bb-legacy-budget-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let bus = AgentEventBus(baseDirectory: tempDir)
        let now = Date()
        let cycle = ComputeCycleWindow.current(resetDay: 1, now: now)
        let legacySnapshot = ComputeBudgetSnapshot(
            updatedAt: now,
            cycleStart: cycle.start,
            nextReset: cycle.nextReset,
            budgetHours: 25,
            usedSeconds: 36_000,
            wallSeconds: 36_000,
            computeRatio: ComputeBudgetSnapshot.defaultComputeRatio,
            isCalibrated: false,
            totalRuns: 5,
            projectBreakdown: [],
            dailyBreakdown: []
        )
        try bus.writeSnapshot(builds: [], updatedAt: now, computeBudget: legacySnapshot)
        try bus.writeComputeUsageCache([
            "run-1": CachedRunComputeUsage(
                runID: "run-1",
                projectID: "p1",
                projectName: "DemoApp",
                startedAt: max(cycle.start, now.addingTimeInterval(-3600)),
                computeSeconds: 36_000,
                usedActionBreakdown: true
            )
        ])

        let suiteName = "bb.legacy.budget.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = BuildMonitorStore(eventBus: bus, defaults: defaults)
        let upgraded = try XCTUnwrap(store.computeBudget)
        XCTAssertFalse(upgraded.dailyBreakdown.isEmpty)
        XCTAssertEqual(upgraded.usedSeconds, 36_000 * ComputeBudgetSnapshot.defaultComputeRatio, accuracy: 1.0)
    }

    @MainActor
    func testLaunchRollsExpiredBudgetForwardEvenWithEmptyCache() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let bus = AgentEventBus(baseDirectory: directory)
        let now = Date()
        let cycle = ComputeCycleWindow.current(resetDay: 1, now: now)
        let old = SampleBuildFixtures.computeBudgetSnapshot(budgetHours: 25, resetDay: 1,
                                                          now: cycle.start.addingTimeInterval(-1))
        try bus.writeSnapshot(builds: [], computeBudget: old)
        let store = BuildMonitorStore(eventBus: bus, defaults: try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString)))
        let current = try XCTUnwrap(store.computeBudget)
        XCTAssertEqual(current.cycleStart, cycle.start)
        XCTAssertGreaterThanOrEqual(current.updatedAt, now)
        XCTAssertEqual(bus.readSnapshot()?.computeBudget?.usedSeconds, 0)
    }
}
