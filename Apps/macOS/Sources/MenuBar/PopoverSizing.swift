import AppKit
import BuildBeaconCore
import SwiftUI

/// AppKit owns the cursor lifetime, including when the window closes during a drag.
struct ResizeCursorRegion: NSViewRepresentable {
    final class Region: NSView {
        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .resizeUpDown)
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ nsView: Region, context: Context) {}
}

struct PopoverPreferredSizeSync: NSViewRepresentable {
    let size: CGSize

    final class SizingView: NSView {
        var requestedSize = CGSize.zero

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            applySize()
        }

        func applySize() {
            guard !AppPresentationCoordinator.isRunningInPreview,
                  let window, String(describing: type(of: window)).contains("Popover"),
                  let controller = window.contentViewController, requestedSize != .zero,
                  controller.preferredContentSize != requestedSize else { return }
            controller.preferredContentSize = requestedSize
        }
    }

    func makeNSView(context: Context) -> SizingView { SizingView() }

    func updateNSView(_ nsView: SizingView, context: Context) {
        nsView.requestedSize = size
        DispatchQueue.main.async { [weak nsView] in nsView?.applySize() }
    }
}

enum PopoverSizing {
    @MainActor
    static func clampedHeight(_ candidate: CGFloat) -> CGFloat {
        let screenCap: CGFloat = {
            if let visibleHeight = NSScreen.main?.visibleFrame.height {
                return max(CGFloat(MonitorPreferences.minMenuBarPopoverHeight), visibleHeight - 64)
            }
            return CGFloat(MonitorPreferences.maxMenuBarPopoverHeight)
        }()
        let upper = min(CGFloat(MonitorPreferences.maxMenuBarPopoverHeight), screenCap)
        return min(upper, max(CGFloat(MonitorPreferences.minMenuBarPopoverHeight), candidate))
    }
}
