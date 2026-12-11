import BuildBeaconCore
import SwiftUI

/// SwiftUI Shape wrapper around `GitHubGlyphRenderer`'s vector Octocat mark.
struct GitHubOctocatShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(GitHubGlyphRenderer.octocatPath(in: rect))
    }
}

/// Compact, balanced CI/CD provider badge shown beside every project name so mixed
/// Xcode Cloud and GitHub Actions boards (including same-name repos) read at a glance.
struct ProviderSourceBadge: View {
    let source: BuildDataSource
    var size: CGFloat = 15

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(badgeBackground)

            switch source {
            case .githubActions:
                GitHubOctocatShape()
                    .fill(colorScheme == .dark ? Color.white.opacity(0.86) : Color.black.opacity(0.78))
                    .frame(width: size * 0.64, height: size * 0.64)
            case .appStoreConnect, .githubChecks:
                Image(systemName: "hammer.fill")
                    .font(.system(size: size * 0.56, weight: .semibold))
                    .foregroundStyle(BeaconTheme.running)
            }
        }
        .frame(width: size, height: size)
        .help(source.displayName)
        .accessibilityLabel(source.displayName)
    }

    private var badgeBackground: Color {
        switch source {
        case .githubActions:
            return colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.07)
        case .appStoreConnect, .githubChecks:
            return BeaconTheme.running.opacity(colorScheme == .dark ? 0.20 : 0.12)
        }
    }
}
