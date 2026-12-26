import BuildBeaconCore
import SwiftUI

/// Rich visual breakdown popover for ComputeBudgetStrip: daily trend bar chart,
/// segmented project share bar, ranked list, and 1-click ASC Usage calibration.
struct ComputeBudgetPopoverContent: View {
    let budget: ComputeBudgetSnapshot
    let isRefreshing: Bool
    var onRefresh: () -> Void
    var onCalibrate: (String) -> String?
    var onResetCalibration: () -> Void
    var onOpenSettings: () -> Void
    var onDismiss: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var showCalibrateForm = false
    @State private var calibrationInput = ""
    @State private var calibrationError: String?

    private static let shareColors: [Color] = [
        Color(red: 0.24, green: 0.60, blue: 0.98),
        Color(red: 0.20, green: 0.78, blue: 0.56),
        Color(red: 0.64, green: 0.44, blue: 0.96),
        Color(red: 0.96, green: 0.58, blue: 0.24),
        Color(red: 0.92, green: 0.38, blue: 0.52),
        Color(red: 0.30, green: 0.74, blue: 0.86)
    ]

    private var barTint: Color {
        switch budget.tier {
        case .normal: return BeaconTheme.running
        case .warning: return BeaconTheme.queued
        case .critical: return BeaconTheme.failed
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            headerSection
            heroMeter

            if !budget.dailyBreakdown.isEmpty {
                dailyTrendChart
            }

            if !budget.projectBreakdown.isEmpty {
                projectShareSection
            }

            if showCalibrateForm {
                calibrateSection
            }

            Divider().opacity(0.5)
            footerActions
        }
        .padding(15)
        .frame(width: 360)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Xcode Cloud Budget")
                    .font(.system(size: 13, weight: .semibold))
                Text(budget.isCalibrated ? "Calibrated" : "Est.")
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(budget.isCalibrated ? BeaconTheme.succeeded : .secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(
                        (budget.isCalibrated ? BeaconTheme.succeeded : Color.primary).opacity(0.12),
                        in: Capsule()
                    )
                Spacer(minLength: 8)
                Text("Resets \(budget.formattedResetDate())")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            Text("\(budget.totalRuns) builds · \(Int((budget.computeRatio * 100).rounded()))% factor of \(budget.formattedWall) wall time")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var heroMeter: some View {
        VStack(alignment: .leading, spacing: 5) {
            GeometryReader { proxy in
                let fraction = max(0.02, min(1.0, budget.usedFraction))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.10))
                    Capsule().fill(barTint).frame(width: max(6, proxy.size.width * fraction))
                }
            }
            .frame(height: 7)

            HStack {
                Text("~\(budget.formattedUsed) used (\(budget.percentUsed)%)")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                Spacer()
                Text("~\(budget.formattedRemaining) left of \(budget.budgetHours)h")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var dailyTrendChart: some View {
        let days = Array(budget.dailyBreakdown.suffix(24))
        let maxSeconds = max(60.0, days.map(\.computeSeconds).max() ?? 60.0)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("DAILY EST. COMPUTE (CURRENT CYCLE)")
                    .font(.system(size: 9.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Peak \(ComputeBudgetSnapshot.formatHoursMinutes(maxSeconds))/day")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }

            HStack(alignment: .bottom, spacing: 3) {
                ForEach(days) { day in
                    let ratio = day.computeSeconds > 0 ? max(0.08, day.computeSeconds / maxSeconds) : 0.04
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(day.computeSeconds > 0 ? barTint.opacity(0.85) : Color.primary.opacity(0.10))
                        .frame(maxWidth: .infinity)
                        .frame(height: max(3, CGFloat(ratio) * 44))
                        .help("\(day.id): ~\(ComputeBudgetSnapshot.formatHoursMinutes(day.computeSeconds)) (\(day.runCount) runs)")
                }
            }
            .frame(height: 46, alignment: .bottom)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(colorScheme == .dark ? 0.045 : 0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            if let first = days.first, let last = days.last {
                HStack {
                    Text(shortDayLabel(first.date))
                    Spacer()
                    Text(shortDayLabel(last.date))
                }
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(.tertiary)
            }
        }
    }

    private var projectShareSection: some View {
        let top = Array(budget.projectBreakdown.prefix(6))
        let total = max(1.0, budget.projectBreakdown.reduce(0.0) { $0 + $1.computeSeconds })
        return VStack(alignment: .leading, spacing: 7) {
            Text("PROJECT SHARE")
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(.secondary)

            GeometryReader { proxy in
                let spacing: CGFloat = 1.5
                let available = max(0, proxy.size.width - CGFloat(max(0, top.count - 1)) * spacing)
                HStack(spacing: spacing) {
                    ForEach(Array(top.enumerated()), id: \.element.id) { idx, item in
                        let w = available * CGFloat(item.computeSeconds / total)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Self.shareColors[idx % Self.shareColors.count])
                            .frame(width: w)
                    }
                }
            }
            .frame(height: 6)
            .clipShape(Capsule())

            VStack(spacing: 5) {
                ForEach(Array(top.enumerated()), id: \.element.id) { idx, item in
                    HStack(spacing: 7) {
                        Circle()
                            .fill(Self.shareColors[idx % Self.shareColors.count])
                            .frame(width: 6.5, height: 6.5)
                        Text(item.projectName)
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                        Spacer()
                        Text("\(item.runCount) runs")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                        Text("~\(item.formattedDuration)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.primary)
                            .frame(minWidth: 50, alignment: .trailing)
                    }
                }
            }
        }
    }

    private var calibrateSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Enter the real Used time from ASC Usage to anchor this cycle:")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                TextField("Used", text: $calibrationInput, prompt: Text("e.g. 5h 22m"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .monospaced))
                    .onSubmit(applyCalibration)
                Button("Apply", action: applyCalibration)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                if budget.isCalibrated {
                    Button("Reset") {
                        onResetCalibration()
                        calibrationError = nil
                        showCalibrateForm = false
                    }
                    .controlSize(.small)
                }
            }
            if let calibrationError {
                Text(calibrationError)
                    .font(.system(size: 10.5))
                    .foregroundStyle(BeaconTheme.failed)
            }
        }
        .padding(9)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var footerActions: some View {
        HStack(spacing: 8) {
            Button(action: onRefresh) {
                Label(isRefreshing ? "Updating…" : "Refresh", systemImage: "arrow.clockwise")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .disabled(isRefreshing)

            Button {
                withAnimation(.easeOut(duration: 0.14)) {
                    showCalibrateForm.toggle()
                }
            } label: {
                Label("Calibrate", systemImage: "scope")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)

            Button {
                onDismiss()
                onOpenSettings()
            } label: {
                Label("Plan", systemImage: "slider.horizontal.3")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                onDismiss()
                openURL(ComputeBudgetSnapshot.ascUsageWebURL)
            } label: {
                Label("ASC Usage", systemImage: "arrow.up.right")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func applyCalibration() {
        let err = onCalibrate(calibrationInput)
        calibrationError = err
        if err == nil {
            calibrationInput = ""
            showCalibrateForm = false
        }
    }

    private func shortDayLabel(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "MMM d"
        return fmt.string(from: date)
    }
}
