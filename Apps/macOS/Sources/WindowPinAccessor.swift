import AppKit
import SwiftUI

/// Applies macOS floating window level (`NSWindow.Level.floating`) to the hosting window
/// so users can pin BuildBeacon above other windows while monitoring builds.
struct WindowPinAccessor: NSViewRepresentable {
    let isPinned: Bool

    func makeNSView(context: Context) -> PinHostView {
        let view = PinHostView()
        view.isPinned = isPinned
        return view
    }

    func updateNSView(_ nsView: PinHostView, context: Context) {
        nsView.isPinned = isPinned
        nsView.applyWindowLevel()
    }

    final class PinHostView: NSView {
        var isPinned: Bool = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            applyWindowLevel()
        }

        func applyWindowLevel() {
            guard !AppPresentationCoordinator.isRunningInPreview, let window else { return }
            let targetLevel: NSWindow.Level = isPinned ? .floating : .normal
            if window.level != targetLevel {
                window.level = targetLevel
            }
        }
    }
}

extension View {
    /// Pins the hosting macOS window above regular windows when `isPinned` is `true`.
    func pinnedWindowLevel(_ isPinned: Bool) -> some View {
        background(
            WindowPinAccessor(isPinned: isPinned)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        )
    }
}
