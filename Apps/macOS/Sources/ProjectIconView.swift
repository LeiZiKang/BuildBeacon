import AppKit
import BuildBeaconCore
import SwiftUI

/// Renders a project's real macOS/iOS app icon inside a crisp squircle, falling back to a monogram badge.
struct ProjectIconView: View {
    let group: ProjectBuildGroup
    var size: CGFloat = 28

    @State private var iconStore = ProjectIconStore.shared

    var body: some View {
        let radius = size * 0.23
        ZStack {
            if let emoji = iconStore.customEmoji(for: group.projectID) {
                emojiBadge(emoji, radius: radius)
            } else if let image = iconStore.icon(for: group.projectID) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            } else {
                fallbackBadge(radius: radius)
            }
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
        .task(id: group.projectID) {
            iconStore.resolveIfNeeded(for: group)
        }
    }

    private func emojiBadge(_ emoji: String, radius: CGFloat) -> some View {
        let palette = Self.palette(for: group.projectName)
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [palette.top.opacity(0.28), palette.bottom.opacity(0.42)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                Text(emoji)
                    .font(.system(size: size * 0.62))
            }
    }

    private func fallbackBadge(radius: CGFloat) -> some View {
        let palette = Self.palette(for: group.projectName)
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [palette.top, palette.bottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                Text(Self.initials(for: group.projectName))
                    .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
    }

    private static func initials(for name: String) -> String {
        let words = name
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { !$0.isEmpty }
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        if let first = words.first {
            return String(first.prefix(2)).uppercased()
        }
        return "?"
    }

    private static func palette(for name: String) -> (top: Color, bottom: Color) {
        let palettes: [(Color, Color)] = [
            (Color(red: 0.22, green: 0.58, blue: 0.98), Color(red: 0.11, green: 0.34, blue: 0.82)),
            (Color(red: 0.19, green: 0.76, blue: 0.54), Color(red: 0.08, green: 0.49, blue: 0.36)),
            (Color(red: 0.62, green: 0.40, blue: 0.96), Color(red: 0.38, green: 0.21, blue: 0.76)),
            (Color(red: 0.96, green: 0.55, blue: 0.20), Color(red: 0.80, green: 0.33, blue: 0.12)),
            (Color(red: 0.92, green: 0.34, blue: 0.48), Color(red: 0.68, green: 0.17, blue: 0.32)),
            (Color(red: 0.16, green: 0.70, blue: 0.84), Color(red: 0.09, green: 0.44, blue: 0.64))
        ]
        var hash = 5381
        for byte in name.utf8 {
            hash = ((hash << 5) &+ hash) &+ Int(byte)
        }
        let idx = abs(hash) % palettes.count
        return palettes[idx]
    }
}
