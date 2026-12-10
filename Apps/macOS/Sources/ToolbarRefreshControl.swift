import SwiftUI

/// Quiet inline refresh control displaying how long ago build status was synced.
struct ToolbarRefreshControl: View {
    let lastUpdated: Date?
    let isRefreshing: Bool
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onRefresh: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onRefresh) {
            HStack(spacing: 5) {
                if isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.68)
                        .frame(width: 12, height: 12)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                }

                updatedLabel
                    .font(.system(size: 11.5))
                    .monospacedDigit()
            }
            .foregroundStyle(isHovering ? .primary : .secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isHovering ? Color.primary.opacity(0.06) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isRefreshing)
        .onHover { isHovering = $0 }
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
        if delta < 10 { return "Just now" }
        if delta < 60 { return "\(delta)s ago" }
        if delta < 3600 { return "\(delta / 60)m ago" }
        return "\(delta / 3600)h ago"
    }
}
