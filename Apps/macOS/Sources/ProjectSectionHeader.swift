import BuildBeaconCore
import SwiftUI

/// Hoverable project group header above each project's build card in the Main Window.
struct ProjectSectionHeader: View {
    let group: ProjectBuildGroup
    var freshness: ProjectFreshness? = nil
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ProjectIconView(group: group, size: 18)
                    .opacity(freshness?.isStale == true ? 0.72 : 1.0)
                Text(group.projectName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(isHovering ? 1.0 : (freshness?.isStale == true ? 0.78 : 0.92)))
                    .lineLimit(1)
                Text(group.primaryBranch)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)

                if group.primarySource == .githubActions {
                    HStack(spacing: 3) {
                        Image(systemName: BuildDataSource.githubActions.symbolName)
                            .font(.system(size: 9, weight: .semibold))
                        Text(BuildDataSource.githubActions.shortBadgeLabel)
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                }

                Spacer(minLength: 8)

                ProjectFreshnessLabel(
                    freshness: freshness,
                    liveTick: liveTick,
                    fixedNow: fixedNow
                )

                Text("·")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.quaternary)

                HStack(spacing: 4) {
                    Text("History")
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(isHovering ? .secondary : .tertiary)
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isHovering ? Color.primary.opacity(0.04) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .help("Inspect \(group.primarySource.shortBadgeLabel) run history for \(group.projectName)")
    }
}
