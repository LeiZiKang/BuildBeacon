import AppKit
import BuildBeaconCore
import SwiftUI

/// Native AppKit menu bar status item + popover controller.
/// Replaces SwiftUI `MenuBarExtra(isInserted:)` which can trigger infinite `AppGraph`
/// recursion (`AppKitWindowController.updateRootHost` <-> `GraphHost.flushTransactions`)
/// when macOS 15 SDK-linked binaries run on macOS 27.
@MainActor
final class StatusBarController: NSObject {
    static let shared = StatusBarController()

    /// Dedicated autosave name avoids colliding with legacy SwiftUI `MenuBarExtra`
    /// default `"Item-0"` visibility entries (`NSStatusItem VisibleCC Item-0 = 0`) on macOS 26/27.
    private static let statusItemAutosaveName = "io.github.leizikang.buildbeacon.statusitem"

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var popoverContentBuilder: (() -> AnyView)?

    private override init() {
        super.init()
    }

    func configure(popoverContentBuilder: @escaping () -> AnyView) {
        self.popoverContentBuilder = popoverContentBuilder
    }

    func sync(mode: AppDisplayMode, summary: DashboardSummary) {
        guard !AppPresentationCoordinator.isRunningInPreview else { return }

        guard mode.showsMenuBarItem else {
            removeStatusItem()
            return
        }

        let item = ensureStatusItem()
        item.isVisible = true
        guard let button = item.button else { return }

        let symbolName = Self.iconName(for: summary)
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "BuildBeacon") {
            let config = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)
            let configured = image.withSymbolConfiguration(config) ?? image
            configured.isTemplate = true
            button.image = configured
        }
        button.toolTip = "BuildBeacon · \(summary.headline)"
        button.imagePosition = summary.menuBarBadgeText == nil ? .imageOnly : .imageLeading
        if let badge = summary.menuBarBadgeText {
            button.title = " \(badge)"
            button.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        } else {
            button.title = ""
        }
    }

    func closePopover() {
        popover?.performClose(nil)
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let existing = statusItem {
            return existing
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = Self.statusItemAutosaveName
        item.isVisible = true
        if let button = item.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
        }
        statusItem = item
        return item
    }

    private func removeStatusItem() {
        closePopover()
        if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
            statusItem = nil
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        if let popover, popover.isShown {
            popover.performClose(sender)
            return
        }
        guard let builder = popoverContentBuilder else { return }
        let pop = popover ?? makePopover()
        pop.contentViewController = NSHostingController(rootView: builder())
        pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp?.activate(ignoringOtherApps: true)
    }

    private func makePopover() -> NSPopover {
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        popover = pop
        return pop
    }

    private static func iconName(for summary: DashboardSummary) -> String {
        if summary.isAllStale {
            return "exclamationmark.icloud"
        }
        if summary.activeCount > 0 {
            return "dot.radiowaves.left.and.right"
        }
        if summary.failedLatestProjects > 0 {
            return "exclamationmark.icloud.fill"
        }
        return "cloud.fill"
    }
}
