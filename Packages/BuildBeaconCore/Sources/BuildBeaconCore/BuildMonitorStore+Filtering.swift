import Foundation

extension BuildMonitorStore {
    public var isFilteringProjects: Bool { !selectedProjectIDs.isEmpty }
    public var isSearching: Bool { !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    public var hasFilters: Bool { isFilteringProjects || filter != .all || isSearching }

    /// Keep the picker independent of the status tab and text search.
    public var availableProjects: [ProjectBuildGroup] {
        ProjectBuildGroup.group(builds).sorted { lhs, rhs in
            let active = lhs.activeCount > 0
            if active != (rhs.activeCount > 0) { return active }
            let left = lhs.builds.map(\.createdAt).max() ?? .distantPast
            let right = rhs.builds.map(\.createdAt).max() ?? .distantPast
            if left != right { return left > right }
            let order = lhs.projectName.localizedStandardCompare(rhs.projectName)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }

    public var selectedProjects: [ProjectBuildGroup] {
        availableProjects.filter { selectedProjectIDs.contains($0.id) }
    }

    public func toggleProjectFilter(_ projectID: String) {
        if selectedProjectIDs.remove(projectID) == nil, builds.contains(where: { $0.projectID == projectID }) {
            selectedProjectIDs.insert(projectID)
        }
    }

    public func clearProjectFilter() { selectedProjectIDs.removeAll() }

    public func setProjectFilter(_ projectIDs: Set<String>) {
        selectedProjectIDs = projectIDs.intersection(builds.map(\.projectID))
    }

    public func showAllBuilds() {
        clearProjectFilter()
        filter = .all
        searchQuery = ""
    }

    public func filteredBuilds(for status: BuildFilter) -> [CloudBuildRun] {
        let searching = isSearching
        return builds.filter { run in
            guard !isFilteringProjects || selectedProjectIDs.contains(run.projectID) else { return false }
            switch status {
            case .active where !run.state.isActive, .failed where run.state != .failed: return false
            default: break
            }
            return !searching || run.matchesSearch(searchQuery, watchedBy: matchingWatches(for: run).map(\.agentLabel))
        }
    }

    /// The toolbar follows the displayed scope. Background monitoring always uses the full summary.
    public var listSummary: DashboardSummary {
        DashboardSummary.from(runs: filteredBuilds(for: .all), freshness: projectFreshness)
    }

    public var filteredBuilds: [CloudBuildRun] { filteredBuilds(for: filter) }
    public var projectGroups: [ProjectBuildGroup] { ProjectBuildGroup.group(filteredBuilds) }
    public var totalProjectCount: Int { Set(builds.map(\.projectID)).count }
}
