import AppKit
import BuildBeaconCore
import MacPresentationKit
import SwiftUI

/// Drives smooth organic budding (`☁️` -> `☁️ + circle`) and active arc rotation
/// for BuildBeacon's menu bar icon without using any timer when idle or all-clear.
@MainActor
final class MenuBarIconAnimator {
    private var currentState: MenuBarIconState = .idle
    private var currentGlyph: MenuBarSourceGlyph = .cloud
    private var lastDisplayCount: Int = 1
    private var budProgress: CGFloat = 0.0
    private var targetBudProgress: CGFloat = 0.0
    private var ringPhase: Double = 0.0
    private var tooltip: String = "BuildBeacon"
    private var isVisible = false
    private var timer: Timer?
    private weak var statusBarHost: NativeStatusBarHost?

    func sync(
        visible: Bool,
        summary: DashboardSummary,
        host: NativeStatusBarHost
    ) {
        statusBarHost = host
        isVisible = visible
        tooltip = "BuildBeacon · \(summary.headline)"

        guard visible else {
            stopTimer()
            host.removeStatusItem()
            return
        }

        let nextState = MenuBarIconState.from(summary: summary)
        if nextState.activeCount > 0 {
            lastDisplayCount = nextState.activeCount
        }
        currentState = nextState
        currentGlyph = MenuBarSourceGlyph.from(summary: summary)
        targetBudProgress = nextState.hasRunningTasks ? 1.0 : 0.0

        renderNow()
        updateTimerState()
    }

    private func renderNow() {
        guard isVisible, let host = statusBarHost else { return }
        let appearance = MenuBarIconRenderer.appearance(
            state: currentState,
            glyph: currentGlyph,
            displayCount: lastDisplayCount,
            budProgress: budProgress,
            ringPhase: ringPhase,
            tooltip: tooltip
        )
        host.sync(visible: true, appearance: appearance)
    }

    private func updateTimerState() {
        let needsBudAnimation = abs(budProgress - targetBudProgress) > 0.005
        let needsRingSpin = currentState.hasRunningTasks
        if needsBudAnimation || needsRingSpin {
            startTimerIfNeeded(highFPS: needsBudAnimation)
        } else {
            stopTimer()
        }
    }

    private func startTimerIfNeeded(highFPS: Bool) {
        let interval = highFPS ? (1.0 / 30.0) : (1.0 / 12.0)
        if let existing = timer, abs(existing.timeInterval - interval) < 0.005 {
            return
        }
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick(dt: interval)
            }
        }
    }

    private func tick(dt: TimeInterval) {
        guard isVisible else {
            stopTimer()
            return
        }

        let step = CGFloat(dt / MenuBarIconMetrics.budDuration)
        if budProgress < targetBudProgress {
            budProgress = min(targetBudProgress, budProgress + step)
        } else if budProgress > targetBudProgress {
            budProgress = max(targetBudProgress, budProgress - step)
        }

        if currentState.hasRunningTasks {
            ringPhase = (ringPhase + dt * 0.65).truncatingRemainder(dividingBy: 1.0)
        } else {
            ringPhase = 0
        }

        renderNow()
        updateTimerState()
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - Preview Lab Views (hosted by #Preview blocks in MenuBarIconRenderer.swift)

struct MenuBarIconStatesPreview: View {
    private let staticStates: [(String, MenuBarIconState, MenuBarSourceGlyph)] = [
        ("Idle (0)", .idle, .cloud),
        ("All Clear", .succeeded, .cloud),
        ("XC Failed", .failed(count: 2), .cloud),
        ("XC 1 Run", .active(count: 1), .cloud),
        ("XC 3 Run", .active(count: 3), .cloud),
        ("GH 1 Run", .active(count: 1), .github),
        ("GH Failed", .failed(count: 1), .github)
    ]
    private let birthSteps: [CGFloat] = [0.0, 0.25, 0.50, 0.75, 1.0]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            menuBarRow("Dark Menu Bar · States", isDark: true) {
                ForEach(staticStates, id: \.0) { label, state, glyph in
                    menuBarIconTile(label: label, state: state, glyph: glyph, isDark: true)
                }
            }
            menuBarRow("Light Menu Bar · States", isDark: false) {
                ForEach(staticStates, id: \.0) { label, state, glyph in
                    menuBarIconTile(label: label, state: state, glyph: glyph, isDark: false)
                }
            }
            menuBarRow("Circle Birth Sequence (0% → 100%, 2× zoom)", isDark: true) {
                ForEach(birthSteps, id: \.self) { progress in
                    VStack(spacing: 6) {
                        let img = MenuBarIconRenderer.renderPreviewImage(
                            state: .active(count: 2),
                            displayCount: 2,
                            budProgress: progress,
                            isDarkMenuBar: true
                        )
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: img.size.width * 2, height: img.size.height * 2)
                        Text("\(Int(progress * 100))%")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
            }
        }
        .padding(22)
        .background(Color(red: 0.08, green: 0.085, blue: 0.095))
    }

    private func menuBarRow<Content: View>(_ title: String, isDark: Bool, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
            HStack(spacing: 22) {
                content()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                isDark ? Color(red: 0.14, green: 0.15, blue: 0.18) : Color(red: 0.90, green: 0.91, blue: 0.93),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
        }
    }

    private func menuBarIconTile(label: String, state: MenuBarIconState, glyph: MenuBarSourceGlyph, isDark: Bool) -> some View {
        let img = MenuBarIconRenderer.renderPreviewImage(state: state, glyph: glyph, isDarkMenuBar: isDark)
        return VStack(spacing: 6) {
            Image(nsImage: img)
                .interpolation(.high)
                .frame(width: img.size.width, height: img.size.height)
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(isDark ? Color.white.opacity(0.82) : Color(red: 0.12, green: 0.13, blue: 0.16))
        }
    }
}

struct MenuBarIconInteractivePreview: View {
    @State private var state: MenuBarIconState = .succeeded
    @State private var budProgress: Double = 0.0
    @State private var displayCount: Int = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Menu Bar Icon · Cloud + Budding Circle Lab")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)

            HStack(spacing: 16) {
                liveBarBox(title: "Dark Bar (1×)", isDark: true, zoom: 1.0)
                liveBarBox(title: "Light Bar (1×)", isDark: false, zoom: 1.0)
                liveBarBox(title: "Loupe (2.5×)", isDark: true, zoom: 2.5)
            }

            HStack(spacing: 8) {
                modeButton("Idle (Blue)", target: .idle, targetBud: 0)
                modeButton("All Clear", target: .succeeded, targetBud: 0)
                modeButton("Failed", target: .failed(count: 1), targetBud: 0)
                modeButton("1 Running", target: .active(count: 1), targetBud: 1)
                modeButton("3 Running", target: .active(count: 3), targetBud: 1)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Manual Birth Scrub")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((budProgress * 100).rounded()))%")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Slider(value: $budProgress, in: 0...1)
            }
        }
        .padding(22)
        .frame(width: 520)
        .background(Color(red: 0.08, green: 0.085, blue: 0.095))
    }

    private func liveBarBox(title: String, isDark: Bool, zoom: CGFloat) -> some View {
        let img = MenuBarIconRenderer.renderPreviewImage(
            state: state,
            displayCount: displayCount,
            budProgress: budProgress,
            isDarkMenuBar: isDark
        )
        return VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isDark ? Color(red: 0.14, green: 0.15, blue: 0.18) : Color(red: 0.90, green: 0.91, blue: 0.93))
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: img.size.width * zoom, height: img.size.height * zoom)
            }
            .frame(height: 54)
        }
        .frame(maxWidth: .infinity)
    }

    private func modeButton(_ title: String, target: MenuBarIconState, targetBud: Double) -> some View {
        Button(title) {
            state = target
            if target.activeCount > 0 { displayCount = target.activeCount }
            animateBud(to: targetBud)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private func animateBud(to target: Double) {
        let start = budProgress
        let steps = 24
        let stepInterval = MenuBarIconMetrics.budDuration / Double(steps)
        Task { @MainActor in
            for i in 1...steps {
                try? await Task.sleep(for: .seconds(stepInterval))
                let frac = Double(i) / Double(steps)
                budProgress = start + (target - start) * frac
            }
            budProgress = target
        }
    }
}
