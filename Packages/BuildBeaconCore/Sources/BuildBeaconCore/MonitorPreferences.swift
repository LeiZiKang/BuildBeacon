import Foundation

/// Filter mode for the popover and main window lists.
public enum BuildFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case active
    case failed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All"
        case .active: return "Active"
        case .failed: return "Failed"
        }
    }
}

/// Controls where BuildBeacon appears on macOS so users can keep the menu bar uncluttered.
public enum AppDisplayMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case dockOnly
    case dockAndMenuBar
    case menuBarOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dockAndMenuBar: return "Dock & Menu Bar"
        case .dockOnly: return "Dock Only"
        case .menuBarOnly: return "Menu Bar Only"
        }
    }

    public var summary: String {
        switch self {
        case .dockAndMenuBar:
            return "Show the Main Window in the Dock and a live build counter in the menu bar."
        case .dockOnly:
            return "Hide the menu bar item to save space. Runs in the Dock with a live badge on the app icon."
        case .menuBarOnly:
            return "Hide the Dock icon and stay in the menu bar. You can still open the Main Window anytime."
        }
    }

    public var symbolName: String {
        switch self {
        case .dockAndMenuBar: return "macwindow"
        case .dockOnly: return "dock.rectangle"
        case .menuBarOnly: return "menubar.rectangle"
        }
    }

    public var showsDockIcon: Bool {
        self != .menuBarOnly
    }

    public var showsMenuBarItem: Bool {
        self != .dockOnly
    }

    public var opensMainWindowOnLaunch: Bool {
        self != .menuBarOnly
    }
}

/// Non-secret user preferences persisted in UserDefaults.
public struct MonitorPreferences: Codable, Equatable, Sendable {
    public static let defaultMenuBarPopoverHeight: Double = 540
    public static let minMenuBarPopoverHeight: Double = 340
    public static let maxMenuBarPopoverHeight: Double = 780

    public var useAppStoreConnect: Bool
    public var useGitHubFallback: Bool
    public var useGitHubActions: Bool
    public var githubActionsRepos: [String]
    public var activePollSeconds: Int
    public var idlePollSeconds: Int
    public var notifyOnCompletion: Bool
    public var githubRepoLimit: Int
    public var agentHooks: AgentHooksConfig
    public var displayMode: AppDisplayMode
    public var isWindowPinned: Bool
    public var showComputeBudget: Bool
    public var computeBudgetHours: Int
    public var computeBudgetResetDay: Int
    public var computeRatio: Double
    public var computeCalibrationAnchor: ComputeCalibrationAnchor?
    public var customProjectIcons: [String: String]
    public var menuBarPopoverHeight: Double

    public init(
        useAppStoreConnect: Bool = true,
        useGitHubFallback: Bool = true,
        useGitHubActions: Bool = true,
        githubActionsRepos: [String] = [],
        activePollSeconds: Int = 15,
        idlePollSeconds: Int = 60,
        notifyOnCompletion: Bool = true,
        githubRepoLimit: Int = 15,
        agentHooks: AgentHooksConfig = AgentHooksConfig(),
        displayMode: AppDisplayMode = .dockOnly,
        isWindowPinned: Bool = false,
        showComputeBudget: Bool = true,
        computeBudgetHours: Int = 25,
        computeBudgetResetDay: Int = 1,
        computeRatio: Double = ComputeBudgetSnapshot.defaultComputeRatio,
        computeCalibrationAnchor: ComputeCalibrationAnchor? = nil,
        customProjectIcons: [String: String] = [:],
        menuBarPopoverHeight: Double = MonitorPreferences.defaultMenuBarPopoverHeight
    ) {
        self.useAppStoreConnect = useAppStoreConnect
        self.useGitHubFallback = useGitHubFallback
        self.useGitHubActions = useGitHubActions
        self.githubActionsRepos = githubActionsRepos
        self.activePollSeconds = activePollSeconds
        self.idlePollSeconds = idlePollSeconds
        self.notifyOnCompletion = notifyOnCompletion
        self.githubRepoLimit = githubRepoLimit
        self.agentHooks = agentHooks
        self.displayMode = displayMode
        self.isWindowPinned = isWindowPinned
        self.showComputeBudget = showComputeBudget
        self.computeBudgetHours = max(1, computeBudgetHours)
        self.computeBudgetResetDay = max(1, min(computeBudgetResetDay, 31))
        self.computeRatio = min(1.0, max(0.10, computeRatio))
        self.computeCalibrationAnchor = computeCalibrationAnchor
        self.customProjectIcons = customProjectIcons
        self.menuBarPopoverHeight = Self.clampedPopoverHeight(menuBarPopoverHeight)
    }

    public static func clampedPopoverHeight(_ height: Double) -> Double {
        min(maxMenuBarPopoverHeight, max(minMenuBarPopoverHeight, height))
    }

    private enum CodingKeys: String, CodingKey {
        case useAppStoreConnect, useGitHubFallback, useGitHubActions, githubActionsRepos, activePollSeconds, idlePollSeconds, notifyOnCompletion, githubRepoLimit, agentHooks, displayMode, isWindowPinned, showComputeBudget, computeBudgetHours, computeBudgetResetDay, computeRatio, computeCalibrationAnchor, customProjectIcons, menuBarPopoverHeight
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        useAppStoreConnect = try container.decodeIfPresent(Bool.self, forKey: .useAppStoreConnect) ?? true
        useGitHubFallback = try container.decodeIfPresent(Bool.self, forKey: .useGitHubFallback) ?? true
        useGitHubActions = try container.decodeIfPresent(Bool.self, forKey: .useGitHubActions) ?? true
        githubActionsRepos = try container.decodeIfPresent([String].self, forKey: .githubActionsRepos) ?? []
        activePollSeconds = try container.decodeIfPresent(Int.self, forKey: .activePollSeconds) ?? 15
        idlePollSeconds = try container.decodeIfPresent(Int.self, forKey: .idlePollSeconds) ?? 60
        notifyOnCompletion = try container.decodeIfPresent(Bool.self, forKey: .notifyOnCompletion) ?? true
        githubRepoLimit = try container.decodeIfPresent(Int.self, forKey: .githubRepoLimit) ?? 15
        agentHooks = try container.decodeIfPresent(AgentHooksConfig.self, forKey: .agentHooks) ?? AgentHooksConfig()
        displayMode = try container.decodeIfPresent(AppDisplayMode.self, forKey: .displayMode) ?? .dockOnly
        isWindowPinned = try container.decodeIfPresent(Bool.self, forKey: .isWindowPinned) ?? false
        showComputeBudget = try container.decodeIfPresent(Bool.self, forKey: .showComputeBudget) ?? true
        computeBudgetHours = max(1, try container.decodeIfPresent(Int.self, forKey: .computeBudgetHours) ?? 25)
        computeBudgetResetDay = max(1, min(try container.decodeIfPresent(Int.self, forKey: .computeBudgetResetDay) ?? 1, 31))
        computeRatio = min(1.0, max(0.10, try container.decodeIfPresent(Double.self, forKey: .computeRatio) ?? ComputeBudgetSnapshot.defaultComputeRatio))
        computeCalibrationAnchor = try container.decodeIfPresent(ComputeCalibrationAnchor.self, forKey: .computeCalibrationAnchor)
        customProjectIcons = try container.decodeIfPresent([String: String].self, forKey: .customProjectIcons) ?? [:]
        let decodedHeight = try container.decodeIfPresent(Double.self, forKey: .menuBarPopoverHeight) ?? Self.defaultMenuBarPopoverHeight
        menuBarPopoverHeight = Self.clampedPopoverHeight(decodedHeight)
    }
}
