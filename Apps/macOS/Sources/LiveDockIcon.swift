import AppKit
import BuildBeaconCore
import SwiftUI

/// Visual state represented by BuildBeacon's live minimalist Dock icon and Hero beacon.
enum DockIconState: Equatable, Sendable {
    case active(count: Int)
    case failed(count: Int)
    case stale
    case succeeded
    case idle

    static func from(summary: DashboardSummary) -> DockIconState {
        if summary.isAllStale {
            return .stale
        }
        if summary.activeCount > 0 {
            return .active(count: summary.activeCount)
        }
        if summary.failedLatestProjects > 0 {
            return .failed(count: summary.failedLatestProjects)
        }
        if summary.totalProjects > 0 {
            return .succeeded
        }
        return .idle
    }
}

/// Minimalist, glanceable status icon rendered in SwiftUI for both the Main Window Hero
/// header and interactive Xcode Previews (mirrors the live macOS Dock icon 1-to-1).
struct LiveStatusIconView: View {
    let state: DockIconState
    var size: CGFloat = 56
    var isAnimating: Bool = false

    var body: some View {
        if isAnimating, case .active = state {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
                let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                iconCanvas(rotationDegrees: phase * 360.0)
            }
        } else {
            iconCanvas(rotationDegrees: -52)
        }
    }

    private func iconCanvas(rotationDegrees: Double) -> some View {
        let cornerRadius = size * 0.225
        let ringWidth = max(2.5, size * 0.088)
        let ringInset = size * 0.175

        return ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: backgroundGradientColors,
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [accentColor.opacity(0.24), .clear],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.55
                    )
                )

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.20), Color.white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: max(0.75, size * 0.018)
                )

            ringLayer(inset: ringInset, lineWidth: ringWidth, rotationDegrees: rotationDegrees)
            centerGlyph
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private func ringLayer(inset: CGFloat, lineWidth: CGFloat, rotationDegrees: Double) -> some View {
        switch state {
        case .active:
            ZStack {
                Circle()
                    .stroke(accentColor.opacity(0.20), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0.0, to: 0.68)
                    .stroke(
                        AngularGradient(
                            stops: [
                                .init(color: accentColor.opacity(0.15), location: 0.0),
                                .init(color: accentColor, location: 0.45),
                                .init(color: Color(red: 0.42, green: 0.88, blue: 1.0), location: 0.68),
                                .init(color: accentColor.opacity(0.15), location: 0.72)
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(rotationDegrees))
            }
            .padding(inset)

        case .succeeded, .failed, .stale:
            Circle()
                .stroke(accentColor.opacity(0.32), lineWidth: lineWidth)
                .padding(inset)

        case .idle:
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: lineWidth)
                .padding(inset)
        }
    }

    @ViewBuilder
    private var centerGlyph: some View {
        switch state {
        case .active(let count):
            let label = count > 99 ? "99+" : "\(count)"
            let fontSize = label.count >= 3 ? size * 0.28 : (label.count == 2 ? size * 0.36 : size * 0.44)
            Text(label)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)

        case .succeeded:
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                .foregroundStyle(accentColor)

        case .failed:
            Image(systemName: "xmark")
                .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                .foregroundStyle(accentColor)

        case .stale:
            Image(systemName: "exclamationmark")
                .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                .foregroundStyle(accentColor)

        case .idle:
            Image(systemName: "cloud.fill")
                .font(.system(size: size * 0.30, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.55))
        }
    }

    private var accentColor: Color {
        switch state {
        case .active: return BeaconTheme.running
        case .succeeded: return BeaconTheme.succeeded
        case .failed: return BeaconTheme.failed
        case .stale: return BeaconTheme.queued
        case .idle: return .white
        }
    }

    private var backgroundGradientColors: [Color] {
        switch state {
        case .active:
            return [Color(red: 0.11, green: 0.15, blue: 0.24), Color(red: 0.06, green: 0.08, blue: 0.13)]
        case .succeeded:
            return [Color(red: 0.09, green: 0.17, blue: 0.14), Color(red: 0.05, green: 0.10, blue: 0.09)]
        case .failed:
            return [Color(red: 0.20, green: 0.10, blue: 0.12), Color(red: 0.11, green: 0.06, blue: 0.07)]
        case .stale:
            return [Color(red: 0.19, green: 0.15, blue: 0.10), Color(red: 0.10, green: 0.08, blue: 0.06)]
        case .idle:
            return [Color(red: 0.13, green: 0.14, blue: 0.17), Color(red: 0.07, green: 0.08, blue: 0.10)]
        }
    }
}

/// Animates BuildBeacon's live macOS Dock icon using CoreGraphics.
/// Runs a lightweight 12 fps timer only while builds are actively running; zero timer work when idle/done.
@MainActor
final class DockIconController {
    static let shared = DockIconController()

    private var currentState: DockIconState = .idle
    private var animationTimer: Timer?
    private var phase: Double = 0

    private init() {}

    func update(state: DockIconState, showsDockIcon: Bool) {
        guard !AppPresentationCoordinator.isRunningInPreview, let app = NSApp else { return }

        currentState = state
        // The dynamic icon itself renders the active count clearly, so keep the system red badge off.
        app.dockTile.badgeLabel = nil

        guard showsDockIcon else {
            stopAnimation()
            return
        }

        if case .active = state {
            renderAndApply(phase: phase)
            startAnimationIfNeeded()
        } else {
            stopAnimation()
            phase = 0
            renderAndApply(phase: 0)
        }
    }

    private func startAnimationIfNeeded() {
        guard animationTimer == nil else { return }
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 12.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.phase = (self.phase + 0.055).truncatingRemainder(dividingBy: 1.0)
                self.renderAndApply(phase: self.phase)
            }
        }
    }

    private func stopAnimation() {
        animationTimer?.invalidate()
        animationTimer = nil
    }

    private func renderAndApply(phase: Double) {
        guard let app = NSApp else { return }
        app.applicationIconImage = DockIconImageRenderer.render(state: currentState, phase: phase)
        app.dockTile.display()
    }
}
