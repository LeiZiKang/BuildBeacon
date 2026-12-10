import Foundation
import Observation

/// Filter mode for the popover and wallboard lists.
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

/// Non-secret user preferences persisted in UserDefaults.
public struct MonitorPreferences: Codable, Equatable, Sendable {
    public var useAppStoreConnect: Bool
    public var useGitHubFallback: Bool
    public var activePollSeconds: Int
    public var idlePollSeconds: Int
    public var notifyOnCompletion: Bool
    public var githubRepoLimit: Int

    public init(
        useAppStoreConnect: Bool = true,
        useGitHubFallback: Bool = true,
        activePollSeconds: Int = 15,
        idlePollSeconds: Int = 60,
        notifyOnCompletion: Bool = true,
        githubRepoLimit: Int = 15
    ) {
        self.useAppStoreConnect = useAppStoreConnect
        self.useGitHubFallback = useGitHubFallback
        self.activePollSeconds = activePollSeconds
        self.idlePollSeconds = idlePollSeconds
        self.notifyOnCompletion = notifyOnCompletion
        self.githubRepoLimit = githubRepoLimit
    }
}

/// Detects builds that transitioned from an active state to a terminal state between polls.
public enum BuildTransitionDetector {
    public static func detectCompletions(
        previous: [CloudBuildRun],
        current: [CloudBuildRun]
    ) -> [BuildCompletionEvent] {
        let prevByID = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0.state) })
        return current.compactMap { run in
            guard let oldState = prevByID[run.id],
                  oldState.isActive,
                  !run.state.isActive else {
                return nil
            }
            return BuildCompletionEvent(build: run, previousState: oldState)
        }
    }
}

/// Main `@Observable` state store for BuildBeacon's menu bar popover and Wallboard window.
@MainActor
@Observable
public final class BuildMonitorStore {
    public var builds: [CloudBuildRun]
    public var filter: BuildFilter
    public var preferences: MonitorPreferences
    public var isRefreshing: Bool
    public var lastUpdated: Date?
    public var lastError: String?
    public var hasASCCredentials: Bool

    @ObservationIgnored private let keychain: KeychainCredentialStore
    @ObservationIgnored private let ascClient: ASCClient
    @ObservationIgnored private let githubProvider: GitHubChecksProvider
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let isPreviewMode: Bool
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored public var onCompletions: (([BuildCompletionEvent]) -> Void)?

    private static let preferencesKey = "buildbeacon.preferences.v1"

    public init(
        keychain: KeychainCredentialStore = KeychainCredentialStore(),
        ascClient: ASCClient = ASCClient(),
        githubProvider: GitHubChecksProvider = GitHubChecksProvider(),
        defaults: UserDefaults = .standard,
        previewBuilds: [CloudBuildRun]? = nil
    ) {
        self.keychain = keychain
        self.ascClient = ascClient
        self.githubProvider = githubProvider
        self.defaults = defaults
        self.isPreviewMode = previewBuilds != nil
        self.filter = .all
        self.isRefreshing = false
        self.lastError = nil
        self.onCompletions = nil

        if let data = defaults.data(forKey: Self.preferencesKey),
           let decoded = try? JSONDecoder().decode(MonitorPreferences.self, from: data) {
            self.preferences = decoded
        } else {
            self.preferences = MonitorPreferences()
        }

        if let previewBuilds {
            self.builds = previewBuilds
            self.lastUpdated = Date()
            self.hasASCCredentials = true
        } else {
            self.builds = []
            self.lastUpdated = nil
            self.hasASCCredentials = keychain.load()?.isComplete ?? false
        }
    }

    public static func previewActive(now: Date = Date()) -> BuildMonitorStore {
        BuildMonitorStore(previewBuilds: SampleBuildFixtures.activeBoard(now: now))
    }

    public static func previewAllClear(now: Date = Date()) -> BuildMonitorStore {
        BuildMonitorStore(previewBuilds: SampleBuildFixtures.allClearBoard(now: now))
    }

    public var summary: DashboardSummary {
        DashboardSummary.from(runs: builds)
    }

    public var filteredBuilds: [CloudBuildRun] {
        switch filter {
        case .all:
            return builds
        case .active:
            return builds.filter(\.state.isActive)
        case .failed:
            return builds.filter { $0.state == .failed }
        }
    }

    public var projectGroups: [ProjectBuildGroup] {
        ProjectBuildGroup.group(filteredBuilds)
    }

    public func savePreferences(_ updated: MonitorPreferences) {
        preferences = updated
        if let data = try? JSONEncoder().encode(updated) {
            defaults.set(data, forKey: Self.preferencesKey)
        }
    }

    public func loadCredentials() -> ASCCredentials? {
        keychain.load()
    }

    @discardableResult
    public func saveCredentials(_ credentials: ASCCredentials) -> Bool {
        let saved = keychain.save(credentials)
        hasASCCredentials = saved && credentials.isComplete
        return saved
    }

    public func clearCredentials() {
        keychain.clear()
        hasASCCredentials = false
    }

    public func testASCConnection(_ credentials: ASCCredentials) async throws -> Int {
        try await ascClient.testConnection(credentials: credentials)
    }

    public func startPolling() {
        guard !isPreviewMode, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refresh()
                let seconds = self.summary.activeCount > 0
                    ? max(10, self.preferences.activePollSeconds)
                    : max(15, self.preferences.idlePollSeconds)
                try? await Task.sleep(for: .seconds(seconds))
            }
        }
    }

    public func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    public func refresh() async {
        guard !isPreviewMode, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        var collected: [CloudBuildRun] = []
        var errors: [String] = []
        var attemptedAnySource = false

        if preferences.useAppStoreConnect, let creds = keychain.load(), creds.isComplete {
            attemptedAnySource = true
            do {
                let ascRuns = try await ascClient.fetchAllBuildRuns(credentials: creds)
                collected.append(contentsOf: ascRuns)
            } catch {
                errors.append(error.localizedDescription)
            }
        }

        if preferences.useGitHubFallback && (collected.isEmpty || !hasASCCredentials) {
            attemptedAnySource = true
            do {
                let ghRuns = try await githubProvider.fetchXcodeCloudRuns(repoLimit: preferences.githubRepoLimit)
                // Avoid duplicating projects already covered by App Store Connect.
                let ascProjectNames = Set(collected.map { $0.projectName.lowercased() })
                let uniqueGH = ghRuns.filter { !ascProjectNames.contains($0.projectName.lowercased()) }
                collected.append(contentsOf: uniqueGH)
            } catch {
                errors.append(error.localizedDescription)
            }
        }

        if !attemptedAnySource {
            lastError = "Configure an App Store Connect read-only key or enable GitHub CLI mode in Settings."
            return
        }

        if collected.isEmpty && !errors.isEmpty {
            lastError = errors.first
            return
        }

        let sorted = Self.sortRuns(collected)
        let completions = BuildTransitionDetector.detectCompletions(previous: builds, current: sorted)
        builds = sorted
        lastUpdated = Date()
        lastError = errors.isEmpty ? nil : errors.first

        if preferences.notifyOnCompletion && !completions.isEmpty {
            onCompletions?(completions)
        }
    }

    public static func sortRuns(_ runs: [CloudBuildRun]) -> [CloudBuildRun] {
        runs.sorted { lhs, rhs in
            if lhs.state.isActive != rhs.state.isActive {
                return lhs.state.isActive
            }
            if lhs.state.isActive && lhs.state.sortPriority != rhs.state.sortPriority {
                return lhs.state.sortPriority < rhs.state.sortPriority
            }
            return lhs.createdAt > rhs.createdAt
        }
    }
}
