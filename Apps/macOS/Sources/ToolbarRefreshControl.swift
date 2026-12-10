import SwiftUI

/// Toolbar refresh action paired with a live-updating relative "Updated X ago" indicator.
struct ToolbarRefreshControl: View {
    let lastUpdated: Date?
    let isRefreshing: Bool
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onRefresh: () -> Void

    var body: some View {
        Button(action: onRefresh) {
            HStack(spacing: 6) {
                if isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.72)
                        .frame(width: 13, height: 13)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .semibold))
                }

                updatedLabel
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
        }
        .buttonStyle(.borderless)
        .disabled(isRefreshing)
        .help("Refresh Xcode Cloud build status now (⌘R)")
    }

    @ViewBuilder
    private var updatedLabel: some View {
        if isRefreshing {
            Text("Updating…")
        } else if let lastUpdated {
            if liveTick && fixedNow == nil {
                TimelineView(.periodic(from: .now, by: 5)) { context in
                    Text(relativeUpdatedText(from: lastUpdated, now: context.date))
                }
            } else {
                Text(relativeUpdatedText(from: lastUpdated, now: fixedNow ?? Date()))
            }
        } else {
            Text("Not synced")
        }
    }

    private func relativeUpdatedText(from date: Date, now: Date) -> String {
        let delta = max(0, Int(now.timeIntervalSince(date)))
        if delta < 10 { return "Updated just now" }
        if delta < 60 { return "Updated \(delta)s ago" }
        if delta < 3600 { return "Updated \(delta / 60)m ago" }
        return "Updated \(delta / 3600)h ago"
    }
}
