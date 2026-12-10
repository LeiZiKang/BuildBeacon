import BuildBeaconCore
import SwiftUI

/// High-craft Mission Control status header showing active Xcode Cloud thread count at a glance
/// alongside interactive KPI filter pills.
struct HeroTelemetryHeader: View {
    let summary: DashboardSummary
    let selection: MainWindowSelection
    let isSearching: Bool
    let visibleProjectCount: Int
    var liveTick: Bool = true
    var onSelect: (MainWindowSelection) -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var iconState: DockIconState {
        DockIconState.from(summary: summary)
    }

    var body: some View {
        HStack(spacing: 16) {
            LiveStatusIconView(
                state: iconState,
                size: 46,
                isAnimating: liveTick && summary.activeCount > 0
            )
            .shadow(color: statusAccent.opacity(0.28), radius: 10, y: 3)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(heroTitle)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    if summary.activeCount > 0 {
                        Text("LIVE")
                            .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(BeaconTheme.running)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BeaconTheme.running.opacity(0.16), in: Capsule())
                    }
                }

                Text(heroSubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                kpiPill(
                    label: "Running",
                    count: summary.runningCount,
                    tint: BeaconTheme.running,
                    isSelected: selection == .active,
                    target: .active
                )
                kpiPill(
                    label: "Queued",
                    count: summary.queuedCount,
                    tint: BeaconTheme.queued,
                    isSelected: false,
                    target: .active
                )
                kpiPill(
                    label: "Failed",
                    count: summary.failedLatestProjects,
                    tint: BeaconTheme.failed,
                    isSelected: selection == .failed,
                    target: .failed
                )
                kpiPill(
                    label: "Projects",
                    count: summary.totalProjects,
                    tint: BeaconTheme.succeeded,
                    isSelected: selection == .overview,
                    target: .overview
                )
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(headerBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)
        }
    }

    private func kpiPill(
        label: String,
        count: Int,
        tint: Color,
        isSelected: Bool,
        target: MainWindowSelection
    ) -> some View {
        let isHighlighted = count > 0 || isSelected
        return Button {
            onSelect(target)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(count > 0 ? tint : Color.primary.opacity(0.20))
                        .frame(width: 6, height: 6)
                    Text("\(count)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isHighlighted ? .primary : .secondary)
                }
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(minWidth: 72, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? tint.opacity(0.14) : BeaconTheme.elevatedPillSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isSelected ? tint.opacity(0.45) : BeaconTheme.hairline(for: colorScheme),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var headerBackground: some View {
        ZStack(alignment: .leading) {
            BeaconTheme.cardSurface(for: colorScheme)
            LinearGradient(
                colors: [statusAccent.opacity(colorScheme == .dark ? 0.11 : 0.06), .clear],
                startPoint: .leading,
                endPoint: .center
            )
        }
    }

    private var statusAccent: Color {
        switch iconState {
        case .active: return BeaconTheme.running
        case .failed: return BeaconTheme.failed
        case .succeeded: return BeaconTheme.succeeded
        case .idle: return .secondary
        }
    }

    private var heroTitle: String {
        if summary.activeCount > 0 {
            return summary.activeCount == 1
                ? "1 Xcode Cloud Build Running"
                : "\(summary.activeCount) Xcode Cloud Builds Active"
        }
        if summary.failedLatestProjects > 0 {
            return summary.failedLatestProjects == 1
                ? "1 Project Needs Attention"
                : "\(summary.failedLatestProjects) Projects Need Attention"
        }
        if summary.totalProjects > 0 {
            return "All Systems Clear"
        }
        return "Ready to Monitor"
    }

    private var heroSubtitle: String {
        if isSearching {
            return "Showing \(visibleProjectCount) of \(summary.totalProjects) tracked projects"
        }
        if summary.activeCount > 0 {
            return "\(summary.runningCount) running · \(summary.queuedCount) queued across \(summary.totalProjects) projects"
        }
        if summary.failedLatestProjects > 0 {
            return "No active threads · \(summary.totalProjects) projects tracked"
        }
        if summary.totalProjects > 0 {
            return "0 active threads · \(summary.totalProjects) projects passing"
        }
        return "Connect App Store Connect or GitHub CLI in Settings"
    }
}
