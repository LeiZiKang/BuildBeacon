import BuildBeaconCore
import SwiftUI

/// Hoverable project group header above each project's build card in the Main Window.
struct ProjectSectionHeader: View {
    let group: ProjectBuildGroup
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ProjectIconView(group: group, size: 18)
                Text(group.projectName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(isHovering ? 1.0 : 0.92))
                Text(group.primaryBranch)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
                Spacer()
                HStack(spacing: 4) {
                    Text("History")
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(isHovering ? .secondary : .tertiary)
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
        .help("Inspect Xcode Cloud run history for \(group.projectName)")
    }
}
