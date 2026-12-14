import BuildBeaconCore
import SwiftUI

/// Ultra-compact bottom footer strip displaying estimated monthly Xcode Cloud compute-hour budget.
struct ComputeBudgetStrip: View {
    let budget: ComputeBudgetSnapshot
    let isRefreshing: Bool
    var compact: Bool = false
    var onRefresh: () -> Void
    var onCalibrate: (String) -> String?
    var onResetCalibration: () -> Void
    var onOpenSettings: () -> Void
    var onShowInline: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var showingBreakdown = false
    @State private var isHovering = false

    private var barTint: Color {
        switch budget.tier {
        case .normal: return BeaconTheme.running
        case .warning: return BeaconTheme.queued
        case .critical: return BeaconTheme.failed
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

            Button {
                if let onShowInline { onShowInline() } else { showingBreakdown.toggle() }
            } label: {
                ViewThatFits(in: .horizontal) {
                    stripLabel(compact: compact)
                    if !compact { stripLabel(compact: true) }
                }
            }
            .buttonStyle(.plain)
            .onHover { isHovering = $0 }
            .background {
                if onShowInline == nil {
                    Color.clear
                        .popover(isPresented: $showingBreakdown, arrowEdge: .top) {
                            ComputeBudgetPopoverContent(
                                budget: budget, isRefreshing: isRefreshing,
                                onRefresh: onRefresh, onCalibrate: onCalibrate,
                                onResetCalibration: onResetCalibration,
                                onOpenSettings: onOpenSettings, onDismiss: { showingBreakdown = false }
                            )
                        }
                }
            }
            .help("Estimated monthly Xcode Cloud compute usage. Click for daily chart, project share, and calibration.")
        }
    }

    private func stripLabel(compact: Bool) -> some View {
        HStack(spacing: compact ? 7 : 9) {
            Image(systemName: "cloud")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(barTint)

            if !compact {
                Text("Xcode Cloud")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            progressBar
                .frame(width: compact ? 48 : 66, height: 5)

            Text("~\(budget.formattedUsed) / \(budget.budgetHours)h")
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary.opacity(0.88))

            Text("(\(budget.percentUsed)%)")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)

            if !compact {
                Text("·")
                    .foregroundStyle(.quaternary)
                Text("~\(budget.formattedRemaining) left")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 6)

            Text("\(budget.isCalibrated ? "Cal." : "Est.") · Resets \(budget.formattedResetDate())")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
                .lineLimit(1)

            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(isHovering ? .primary : .tertiary)
        }
        .padding(.horizontal, compact ? 14 : 22)
        .padding(.vertical, compact ? 7 : 8)
        .background(isHovering ? Color.primary.opacity(0.03) : .clear)
        .contentShape(Rectangle())
        .lineLimit(1)
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            let fraction = max(0.03, min(1.0, budget.usedFraction))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.10))
                Capsule()
                    .fill(barTint)
                    .frame(width: max(4, proxy.size.width * fraction))
            }
        }
    }
}
