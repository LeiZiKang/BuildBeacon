import BuildBeaconCore
import SwiftUI

/// Refined, interactive project block card for the Overview Wallboard grid.
/// Clicking the card header or footer opens the project's full Xcode Cloud Run History.
struct ProjectCardView: View {
    let group: ProjectBuildGroup
    let watchedLabels: (CloudBuildRun) -> [String]
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onSelectProject: () -> Void
    var onOpenURL: (URL) -> Void

    @State private var isHoveringCard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            cardHeader

            VStack(spacing: 5) {
                ForEach(group.builds.prefix(3)) { build in
                    BuildRowView(
                        build: build,
                        watchedBy: watchedLabels(build),
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        onOpen: onOpenURL
                    )
                }
            }

            Spacer(minLength: 0)

            Divider().opacity(0.35)
            cardFooter
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(cardBackground)
        .overlay(cardBorder)
        .shadow(
            color: .black.opacity(isHoveringCard ? 0.14 : 0.06),
            radius: isHoveringCard ? 12 : 6,
            y: isHoveringCard ? 4 : 2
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
                ProjectIconView(group: group, size: 34)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(group.projectName)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if group.activeCount > 0 {
                            Text("\(group.activeCount) active")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(BuildState.running.tint)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(BuildState.running.tint.opacity(0.14), in: Capsule())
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
                    }
                }

                Spacer(minLength: 6)

                BuildHealthStrip(runs: group.builds, maxBars: 5, barWidth: 3.5, barHeight: 14)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHoveringCard ? .primary : .tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("View Xcode Cloud run history for \(group.projectName)")
    }

    private var cardFooter: some View {
        Button(action: onSelectProject) {
            HStack(spacing: 6) {
                Label("Run History", systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isHoveringCard ? Color.accentColor : .secondary)
                Spacer()
                Text(group.primarySource.displayName)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor).opacity(isHoveringCard ? 0.92 : 0.72))
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(borderColor, lineWidth: isHoveringCard || group.activeCount > 0 ? 1 : 0.75)
    }

    private var borderColor: Color {
        if group.activeCount > 0 {
            return BuildState.running.tint.opacity(isHoveringCard ? 0.50 : 0.30)
        }
        if group.hasFailure {
            return BuildState.failed.tint.opacity(isHoveringCard ? 0.45 : 0.25)
        }
        return Color.primary.opacity(isHoveringCard ? 0.18 : 0.08)
    }
}
