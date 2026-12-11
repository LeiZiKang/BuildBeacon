import BuildBeaconCore
import SwiftUI

/// Quiet per-app freshness indicator: shows "Checked 15s ago" when live, or an amber
/// "Stale" / "Auth expired" pill with the last successful check time when stale.
struct ProjectFreshnessLabel: View {
    let freshness: ProjectFreshness?
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var compact: Bool = false

    var body: some View {
        if let freshness {
            if liveTick && fixedNow == nil {
                TimelineView(.periodic(from: .now, by: 10)) { context in
                    content(freshness: freshness, now: context.date)
                }
            } else {
                content(freshness: freshness, now: fixedNow ?? Date())
            }
        }
    }

    @ViewBuilder
    private func content(freshness: ProjectFreshness, now: Date) -> some View {
        let elapsed = RelativeBuildTime.checkedAgoString(for: freshness.lastCheckedAt, now: now)
        if let reason = freshness.staleReason {
            HStack(spacing: 5) {
                HStack(spacing: 3) {
                    Image(systemName: reason == .authExpired ? "key.slash.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: compact ? 8 : 8.5, weight: .semibold))
                    Text(reason.badgeLabel)
                        .font(.system(size: compact ? 9.5 : 10, weight: .semibold))
                }
                .foregroundStyle(BeaconTheme.queued)
                .padding(.horizontal, compact ? 5.5 : 6.5)
                .padding(.vertical, 2)
                .background(BeaconTheme.queued.opacity(0.13), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(BeaconTheme.queued.opacity(0.28), lineWidth: 0.5)
                )

                Text(compact ? elapsed : "checked \(elapsed)")
                    .font(.system(size: compact ? 10 : 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .help(freshness.errorMessage ?? "\(reason.summaryLabel) · last checked \(elapsed)")
        } else {
            Text(compact ? elapsed : "Checked \(elapsed)")
                .font(.system(size: compact ? 10 : 10.5, design: .monospaced))
                .foregroundStyle(.tertiary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .help("Last checked \(freshness.lastCheckedAt.formatted(date: .abbreviated, time: .shortened))")
        }
    }
}

/// Top-bar status icon that explicitly replaces green "All clear" with an amber stale mark
/// whenever cached projects can no longer be verified live.
struct HeaderFreshnessMark: View {
    let summary: DashboardSummary
    let fallbackState: BuildState
    var isAnimating: Bool = false

    var body: some View {
        if summary.isAllStale {
            Image(systemName: summary.hasAuthExpiration ? "key.slash.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(BeaconTheme.queued)
                .frame(width: 14, height: 14)
        } else {
            MinimalStatusMark(state: fallbackState, isAnimating: isAnimating)
        }
    }
}

/// Top-bar status summary showing live build counts, All clear, or explicit Stale / Auth expired.
struct WallboardStatusSummary: View {
    let summary: DashboardSummary
    var isAnimating: Bool = false

    private var fallbackState: BuildState {
        if summary.runningCount > 0 { return .running }
        if summary.queuedCount > 0 { return .queued }
        if summary.failedLatestProjects > 0 { return .failed }
        return .succeeded
    }

    private var title: String {
        if summary.isAllStale { return "Stale" }
        if summary.runningCount > 0 { return "\(summary.runningCount) running" }
        if summary.queuedCount > 0 { return "\(summary.queuedCount) queued" }
        if summary.failedLatestProjects > 0 { return "\(summary.failedLatestProjects) failed" }
        return summary.totalProjects > 0 ? "All clear" : "Idle"
    }

    private var subtitle: String? {
        if summary.isAllStale && summary.hasAuthExpiration {
            return "Auth expired"
        }
        if summary.runningCount > 0 && summary.queuedCount > 0 {
            return "\(summary.queuedCount) queued"
        }
        return nil
    }

    var body: some View {
        HStack(spacing: 8) {
            HeaderFreshnessMark(
                summary: summary,
                fallbackState: fallbackState,
                isAnimating: isAnimating
            )
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(summary.isAllStale ? BeaconTheme.queued : .primary)
                    .monospacedDigit()

                if let subtitle {
                    Text("·")
                        .font(.system(size: 12))
                        .foregroundStyle(.quaternary)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(BeaconTheme.queued)
                        .monospacedDigit()
                }
            }
        }
    }
}

/// Bottom warning banner for refresh/auth errors with a direct Settings action when ASC auth expires.
struct WallboardErrorBar: View {
    let message: String
    let isAuthExpired: Bool
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isAuthExpired ? "key.slash.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(BeaconTheme.queued)

            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Spacer(minLength: 8)

            if isAuthExpired {
                Button("Update Key", action: onOpenSettings)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 8)
        .background(BeaconTheme.queued.opacity(0.09))
    }
}
