import BuildBeaconCore
import SwiftUI

/// Cohesive Mission Control project card with hairline-separated build rows,
/// subtle status accent rail, and zero dead space or nested box-in-box clutter.
struct ProjectCardView: View {
    let group: ProjectBuildGroup
    let watchedLabels: (CloudBuildRun) -> [String]
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onSelectProject: () -> Void
    var onOpenURL: (URL) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHoveringCard = false

    private var visibleBuilds: [CloudBuildRun] {
        Array(group.builds.prefix(3))
    }

    private var runningCount: Int {
        group.builds.filter { $0.state == .running }.count
    }

    private var queuedCount: Int {
        group.builds.filter { $0.state == .queued }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader

            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

            VStack(spacing: 0) {
                ForEach(Array(visibleBuilds.enumerated()), id: \.element.id) { index, build in
                    BuildRowView(
                        build: build,
                        projectName: group.projectName,
                        watchedBy: watchedLabels(build),
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        onOpen: onOpenURL
                    )
                    if index < visibleBuilds.count - 1 {
                        Rectangle()
                            .fill(BeaconTheme.hairline(for: colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 38)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(cardBackground)
        .overlay(topAccentStrip, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(cardBorder)
        .shadow(
            color: shadowColor,
            radius: isHoveringCard ? 14 : 6,
            y: isHoveringCard ? 5 : 2
        )
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHoveringCard = hovering
            }
        }
    }

    private var cardHeader: some View {
        Button(action: onSelectProject) {
            HStack(spacing: 11) {
                ProjectIconView(group: group, size: 36)

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 7) {
                        Text(group.projectName)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if runningCount > 0 {
                            Text("\(runningCount) running")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(BeaconTheme.running)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(BeaconTheme.running.opacity(0.16), in: Capsule())
                        } else if queuedCount > 0 {
                            Text("\(queuedCount) queued")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(BeaconTheme.queued)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(BeaconTheme.queued.opacity(0.16), in: Capsule())
                        } else if group.hasFailure {
                            Text("Failed")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(BeaconTheme.failed)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(BeaconTheme.failed.opacity(0.15), in: Capsule())
                        }
                    }

                    HStack(spacing: 5) {
                        Text(group.primaryBranch)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                        if let latest = group.latestBuild {
                            Text("·")
                                .foregroundStyle(.quaternary)
                            Text(RelativeBuildTime.string(for: latest.createdAt, now: fixedNow ?? Date()))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Text("·")
                            .foregroundStyle(.quaternary)
                        Text(group.primarySource.displayName)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer(minLength: 6)

                BuildHealthStrip(runs: group.builds, maxBars: 5, barWidth: 3.5, barHeight: 14)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHoveringCard ? .primary : .tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("View Xcode Cloud run history for \(group.projectName)")
    }

    @ViewBuilder
    private var topAccentStrip: some View {
        if let accent = statusAccent {
            Rectangle()
                .fill(accent.opacity(0.85))
                .frame(height: 2.5)
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(BeaconTheme.cardSurface(for: colorScheme, hovering: isHoveringCard))
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(borderColor, lineWidth: isHoveringCard || group.activeCount > 0 ? 1 : 0.85)
    }

    private var statusAccent: Color? {
        if runningCount > 0 { return BeaconTheme.running }
        if queuedCount > 0 { return BeaconTheme.queued }
        if group.hasFailure { return BeaconTheme.failed }
        return nil
    }

    private var borderColor: Color {
        if runningCount > 0 {
            return BeaconTheme.running.opacity(isHoveringCard ? 0.55 : 0.34)
        }
        if queuedCount > 0 {
            return BeaconTheme.queued.opacity(isHoveringCard ? 0.52 : 0.32)
        }
        if group.hasFailure {
            return BeaconTheme.failed.opacity(isHoveringCard ? 0.50 : 0.30)
        }
        return colorScheme == .dark
            ? Color.white.opacity(isHoveringCard ? 0.16 : 0.085)
            : Color.black.opacity(isHoveringCard ? 0.14 : 0.08)
    }

    private var shadowColor: Color {
        if colorScheme == .dark {
            return Color.black.opacity(isHoveringCard ? 0.32 : 0.18)
        }
        return Color.black.opacity(isHoveringCard ? 0.10 : 0.05)
    }
}
