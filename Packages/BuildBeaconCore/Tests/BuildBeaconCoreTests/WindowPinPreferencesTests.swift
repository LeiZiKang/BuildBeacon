import Foundation
import XCTest
@testable import BuildBeaconCore

final class WindowPinPreferencesTests: XCTestCase {
    func testMonitorPreferencesDefaultsToUnpinnedAndDecodesLegacyJSON() throws {
        XCTAssertFalse(MonitorPreferences().isWindowPinned)

        // Existing saved preferences written prior to v0.5.4 omit `isWindowPinned`.
        let legacyJSON = #"{"displayMode":"dockOnly","activePollSeconds":20}"#
        let decoded = try JSONDecoder().decode(MonitorPreferences.self, from: Data(legacyJSON.utf8))
        XCTAssertFalse(decoded.isWindowPinned)
        XCTAssertEqual(decoded.displayMode, .dockOnly)
        XCTAssertEqual(decoded.activePollSeconds, 20)
    }

    func testMonitorPreferencesRoundTripsPinnedWindowState() throws {
        let prefs = MonitorPreferences(displayMode: .dockAndMenuBar, isWindowPinned: true)
        let data = try JSONEncoder().encode(prefs)
        let decoded = try JSONDecoder().decode(MonitorPreferences.self, from: data)
        XCTAssertTrue(decoded.isWindowPinned)
        XCTAssertEqual(decoded.displayMode, .dockAndMenuBar)
    }
}
