import BuildBeaconCore
import SwiftUI

/// Cohesive visual tokens for BuildBeacon's Precision Mission Control style.
enum BeaconTheme {
    /// Electric Xcode blue for active/running builds.
    static let running = Color(red: 0.22, green: 0.60, blue: 1.0)
    /// Warm amber for queued builds.
    static let queued = Color(red: 0.96, green: 0.64, blue: 0.16)
    /// Crisp emerald for succeeded / all-clear states.
    static let succeeded = Color(red: 0.19, green: 0.78, blue: 0.49)
    /// Coral red for failed builds.
    static let failed = Color(red: 0.95, green: 0.30, blue: 0.33)
    /// Subtle neutral for canceled or inactive states.
    static let neutral = Color.secondary

    static func canvasBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.085, green: 0.095, blue: 0.115)
            : Color(red: 0.955, green: 0.962, blue: 0.975)
    }

    static func cardSurface(for scheme: ColorScheme, hovering: Bool = false) -> Color {
        if scheme == .dark {
            return hovering
                ? Color(red: 0.135, green: 0.148, blue: 0.178)
                : Color(red: 0.115, green: 0.127, blue: 0.153)
        }
        return hovering
            ? Color.white
            : Color.white.opacity(0.92)
    }

    static func elevatedPillSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.055)
            : Color.black.opacity(0.04)
    }

    static func hairline(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.08)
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
