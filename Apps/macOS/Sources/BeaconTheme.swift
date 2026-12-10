import BuildBeaconCore
import SwiftUI

/// Cohesive, restrained visual tokens for BuildBeacon's Editorial style.
enum BeaconTheme {
    /// Electric Xcode blue for active/running builds.
    static let running = Color(red: 0.22, green: 0.60, blue: 1.0)
    /// Warm amber for queued builds.
    static let queued = Color(red: 0.95, green: 0.65, blue: 0.18)
    /// Crisp emerald for succeeded / all-clear states.
    static let succeeded = Color(red: 0.19, green: 0.78, blue: 0.49)
    /// Coral red for failed builds.
    static let failed = Color(red: 0.94, green: 0.32, blue: 0.35)
    /// Subtle neutral for canceled or inactive states.
    static let neutral = Color.secondary
    /// Restrained cool indigo for coding-agent watch pills.
    static let agentTint = Color(red: 0.58, green: 0.53, blue: 0.96)

    static func canvasBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.082, green: 0.085, blue: 0.092)
            : Color(red: 0.965, green: 0.968, blue: 0.974)
    }

    static func cardSurface(for scheme: ColorScheme, hovering: Bool = false) -> Color {
        if scheme == .dark {
            return hovering
                ? Color.white.opacity(0.062)
                : Color.white.opacity(0.038)
        }
        return hovering
            ? Color.white
            : Color.white.opacity(0.92)
    }

    static func hairline(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.075)
    }

    static func segmentedTrack(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.04)
            : Color.black.opacity(0.045)
    }

    static func segmentedThumb(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.11)
            : Color.white
    }

    static func segmentedThumbBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.12)
            : Color.black.opacity(0.07)
    }

    /// Strips a redundant leading project name from Xcode Cloud workflow names,
    /// e.g. "WorkIgnore | TestFlight | Archive - macOS" -> "TestFlight · Archive - macOS".
    static func cleanWorkflowName(_ workflowName: String, projectName: String) -> String {
        let trimmed = workflowName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return workflowName }

        let parts = trimmed
            .components(separatedBy: "|")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if parts.count >= 2, parts[0].caseInsensitiveCompare(projectName) == .orderedSame {
            return parts.dropFirst().joined(separator: " · ")
        }
        if parts.count >= 2 {
            return parts.joined(separator: " · ")
        }

        let dashPrefix = "\(projectName) - "
        if trimmed.lowercased().hasPrefix(dashPrefix.lowercased()) {
            let remainder = String(trimmed.dropFirst(dashPrefix.count))
            if !remainder.isEmpty { return remainder }
        }
        return trimmed
    }
}
