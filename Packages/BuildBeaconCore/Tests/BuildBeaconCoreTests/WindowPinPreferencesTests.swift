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

    @MainActor
    func testSavePreferencesNotifiesAppLevelPresentationInvalidationForMenuBarOnly() {
        let suiteName = "buildbeacon.test.presentation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appending(path: "buildbeacon-pres-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = BuildMonitorStore(
            eventBus: AgentEventBus(baseDirectory: tempDir),
            defaults: defaults
        )

        var invalidationCount = 0
        store.onPresentationInvalidated = {
            invalidationCount += 1
        }

        var updated = store.preferences
        updated.displayMode = .menuBarOnly
        store.savePreferences(updated)

        XCTAssertEqual(invalidationCount, 1)
        XCTAssertEqual(store.preferences.displayMode, .menuBarOnly)
        XCTAssertEqual(BuildMonitorStore.savedDisplayMode(defaults: defaults), .menuBarOnly)
    }
}
