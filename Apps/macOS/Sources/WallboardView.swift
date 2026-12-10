import BuildBeaconCore
import SwiftUI

/// Main Window & multi-project CI Wallboard supporting Dock-only or menu-bar presentation.
struct WallboardView: View {
    @Bindable var store: BuildMonitorStore
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpenSettings: () -> Void

    @Environment(\.openURL) private var openURL

    private let columns = [
        GridItem(.adaptive(minimum: 320, maximum: 520), spacing: 14, alignment: .top)
    ]

    var body: some View {
        VStack(spacing: 0) {
            kpiHeader
            Divider().opacity(0.5)

            if store.projectGroups.isEmpty {
                emptyStateView
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(store.projectGroups) { group in
                            projectCard(group)
                        }
                    }
                    .padding(18)
                }
            }

            if let error = store.lastError {
                errorBar(error)
            }

            Divider().opacity(0.5)
            statusFooter
        }
        .frame(minWidth: 720, minHeight: 460)
        .searchable(
            text: $store.searchQuery,
            placement: .toolbar,
            prompt: "Search projects"
        )
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Picker("Filter", selection: $store.filter) {
                    ForEach(BuildFilter.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                Menu {
                    Picker("Display Mode", selection: displayModeBinding) {
                        ForEach(AppDisplayMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.symbolName).tag(mode)
                        }
                    }
                } label: {
                    Label(store.preferences.displayMode.title, systemImage: store.preferences.displayMode.symbolName)
                }
                .help("Choose whether BuildBeacon appears in the Dock, the menu bar, or both")

                Button {
                    Task { await store.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(store.isRefreshing)

                Button(action: onOpenSettings) {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
    }

    private var displayModeBinding: Binding<AppDisplayMode> {
        Binding(
            get: { store.preferences.displayMode },
            set: { newMode in
                var updated = store.preferences
                updated.displayMode = newMode
                store.savePreferences(updated)
            }
        )
    }

    private func errorBar(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(BuildState.queued.tint)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(BuildState.queued.tint.opacity(0.09))
    }

    @ViewBuilder
    private var emptyStateView: some View {
        if store.isSearching {
            ContentUnavailableView {
                Label("No Matching Projects", systemImage: "magnifyingglass")
            } description: {
                Text("No project blocks match \"\(store.searchQuery)\".")
            } actions: {
                Button("Clear Search") {
                    store.searchQuery = ""
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if !store.builds.isEmpty {
            ContentUnavailableView {
                Label("Nothing in \(store.filter.title)", systemImage: "checkmark.circle")
            } description: {
                Text("Switch the filter back to All to inspect every tracked project.")
            } actions: {
                Button("Show All") {
                    store.filter = .all
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                Label("No Builds Tracked", systemImage: "cloud")
            } description: {
                Text("Connect a read-only App Store Connect key or enable GitHub CLI mode in Settings to monitor all Xcode Cloud projects.")
            } actions: {
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var statusFooter: some View {
        HStack(spacing: 12) {
            Label(store.preferences.displayMode.title, systemImage: store.preferences.displayMode.symbolName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            if store.preferences.displayMode == .dockOnly {
                Text("Menu bar icon hidden")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)
            }

            if store.isSearching {
                Text("Showing \(store.projectGroups.count) of \(store.totalProjectCount) projects")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let updated = store.lastUpdated {
                Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            } else {
                Text("Not synced yet")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }

    private var kpiHeader: some View {
        HStack(spacing: 12) {
            kpiTile(
                title: "Running",
                value: "\(store.summary.runningCount)",
                symbol: "bolt.circle.fill",
                tint: BuildState.running.tint
            )
            kpiTile(
                title: "Queued",
                value: "\(store.summary.queuedCount)",
                symbol: "clock.fill",
                tint: BuildState.queued.tint
            )
            kpiTile(
                title: "Needs Attention",
                value: "\(store.summary.failedLatestProjects)",
                symbol: "exclamationmark.octagon.fill",
                tint: store.summary.failedLatestProjects > 0 ? BuildState.failed.tint : .secondary
            )
            kpiTile(
                title: "Projects",
                value: "\(store.summary.totalProjects)",
                symbol: "square.stack.3d.up.fill",
                tint: BuildState.succeeded.tint
            )
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private func kpiTile(title: String, value: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func projectCard(_ group: ProjectBuildGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ProjectIconView(group: group, size: 28)
                Text(group.projectName)
                    .font(.system(size: 15, weight: .bold))
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(group.builds.prefix(5)) { run in
                        Circle()
                            .fill(run.state.tint)
                            .frame(width: 7, height: 7)
                    }
                }
            }

            VStack(spacing: 8) {
                ForEach(group.builds.prefix(3)) { build in
                    BuildRowView(
                        build: build,
                        watchedBy: store.matchingWatches(for: build).map(\.agentLabel),
                        liveTick: liveTick,
                        fixedNow: fixedNow
                    ) { url in
                        openURL(url)
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.background)
                .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    group.activeCount > 0 ? BuildState.running.tint.opacity(0.35) : Color.primary.opacity(0.08),
                    lineWidth: 1
                )
        )
    }
}
