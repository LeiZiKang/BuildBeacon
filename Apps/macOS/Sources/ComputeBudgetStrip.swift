import BuildBeaconCore
import SwiftUI

/// Ultra-compact bottom footer strip displaying estimated monthly Xcode Cloud compute-hour budget.
struct ComputeBudgetStrip: View {
    let budget: ComputeBudgetSnapshot
    let isRefreshing: Bool
    var compact: Bool = false
    var onRefresh: () -> Void
    var onOpenSettings: () -> Void

    @Environment(\.openURL) private var openURL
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
                showingBreakdown.toggle()
            } label: {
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

                    Text("\(budget.formattedUsed) / \(budget.budgetHours)h")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.88))

                    Text("(\(budget.percentUsed)%)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)

                    if !compact {
                        Text("·")
                            .foregroundStyle(.quaternary)
                        Text("\(budget.formattedRemaining) left")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 6)

                    Text("Est. · Resets \(budget.formattedResetDate())")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(isHovering ? .secondary : .tertiary)
                }
                .padding(.horizontal, compact ? 14 : 22)
                .padding(.vertical, compact ? 7 : 8)
                .background(isHovering ? Color.primary.opacity(0.03) : .clear)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovering = $0 }
            .popover(isPresented: $showingBreakdown, arrowEdge: .top) {
                breakdownPopover
            }
            .help("Estimated monthly Xcode Cloud compute usage. Click for per-project breakdown.")
        }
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

    private var breakdownPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Xcode Cloud Compute Budget")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Estimated from action compute time via official ASC API · \(budget.totalRuns) runs")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                progressBar.frame(height: 7)
                HStack {
                    Text("\(budget.formattedUsed) used (\(budget.percentUsed)%)")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    Spacer()
                    Text("\(budget.formattedRemaining) remaining of \(budget.budgetHours)h")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            if !budget.projectBreakdown.isEmpty {
                Divider().opacity(0.5)
                VStack(alignment: .leading, spacing: 6) {
                    Text("BY PROJECT (CURRENT CYCLE)")
                        .font(.system(size: 9.5, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)

                    ForEach(budget.projectBreakdown.prefix(8)) { item in
                        HStack(spacing: 8) {
                            Text(item.projectName)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            Text("\(item.runCount) runs")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                            Text(item.formattedDuration)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.primary)
                                .frame(minWidth: 46, alignment: .trailing)
                        }
                    }
                }
            }

            Divider().opacity(0.5)

            HStack(spacing: 8) {
                Button(action: onRefresh) {
                    Label(isRefreshing ? "Updating…" : "Refresh", systemImage: "arrow.clockwise")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .disabled(isRefreshing)

                Button {
                    showingBreakdown = false
                    onOpenSettings()
                } label: {
                    Label("Plan & Reset Day", systemImage: "slider.horizontal.3")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)

                Spacer()

                Button {
                    showingBreakdown = false
                    openURL(ComputeBudgetSnapshot.ascUsageWebURL)
                } label: {
                    Label("ASC Usage", systemImage: "arrow.up.right")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 330)
    }
}
