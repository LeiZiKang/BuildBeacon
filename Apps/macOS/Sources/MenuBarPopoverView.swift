import AppKit
import BuildBeaconCore
import SwiftUI

/// Compact macOS menu bar popover listing live and recent Xcode Cloud builds across all projects.
struct MenuBarPopoverView: View {
    @Bindable var store: BuildMonitorStore
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpenMainWindow: () -> Void
    var onSelectProject: ((String) -> Void)? = nil
    var onOpenSettings: () -> Void
    var onCheckForUpdates: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().opacity(0.5)
            filterBar
            searchBar

            if store.projectGroups.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(store.projectGroups) { group in
                            projectSection(group)
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 420)
            }

            if let error = store.lastError {
                errorBanner(error)
            }

            Divider().opacity(0.5)
            footerBar
        }
        .frame(width: 392)
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(headerTint.opacity(0.16))
                    .frame(width: 32, height: 32)
                Image(systemName: store.summary.activeCount > 0 ? "dot.radiowaves.left.and.right" : "checkmark.icloud.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(headerTint)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("BuildBeacon")
                    .font(.system(size: 13.5, weight: .bold))
                Text(store.summary.headline)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(store.summary.activeCount > 0 ? headerTint : .secondary)
            }

            Spacer(minLength: 6)

            Button {
                Task { await store.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .disabled(store.isRefreshing)
            .help("Refresh now")

            Button(action: onOpenMainWindow) {
                Image(systemName: "macwindow")
                    .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .help("Open Main Window")

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .help("Settings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var filterBar: some View {
        HStack(spacing: 6) {
            ForEach(BuildFilter.allCases) { item in
                let count = count(for: item)
                let selected = store.filter == item
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        store.filter = item
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(item.title)
                        if count > 0 {
                            Text("\(count)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(selected ? Color.white.opacity(0.22) : Color.primary.opacity(0.08), in: Capsule())
                        }
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(selected ? .white : .primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(selected ? headerTint : Color.primary.opacity(0.05), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search projects…", text: $store.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
            if store.isSearching {
                Button {
                    store.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func projectSection(_ group: ProjectBuildGroup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                if let onSelectProject {
                    onSelectProject(group.projectID)
                } else {
                    onOpenMainWindow()
                }
            } label: {
                HStack(spacing: 7) {
                    ProjectIconView(group: group, size: 20)
                    Text(group.projectName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if group.activeCount > 0 {
                        Text("\(group.activeCount) active")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(BuildState.running.tint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(BuildState.running.tint.opacity(0.14), in: Capsule())
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Inspect \(group.projectName) run history")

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

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: store.isSearching ? "magnifyingglass" : (store.builds.isEmpty ? "cloud.fill" : "checkmark.circle.fill"))
                .font(.system(size: 28))
                .foregroundStyle(store.isSearching || store.builds.isEmpty ? Color.secondary : BuildState.succeeded.tint)
            Text(
                store.isSearching
                    ? "No matching projects"
                    : (store.builds.isEmpty ? "No Xcode Cloud builds discovered" : "Nothing matches this filter")
            )
            .font(.system(size: 13, weight: .semibold))
            Text(
                store.isSearching
                    ? "No project blocks match \"\(store.searchQuery)\"."
                    : (store.builds.isEmpty
                        ? "Connect a read-only App Store Connect API key or enable GitHub CLI mode in Settings."
                        : "Switch back to All to inspect recent completed runs.")
            )
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 280)

            if store.isSearching {
                Button("Clear Search") {
                    store.searchQuery = ""
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .padding(.top, 2)
            } else if store.builds.isEmpty {
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 20)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(BuildState.queued.tint)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(BuildState.queued.tint.opacity(0.09))
    }

    private var footerBar: some View {
        HStack {
            if let updated = store.lastUpdated {
                Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            } else {
                Text("Not synced yet")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            if let onCheckForUpdates {
                Button("Updates", action: onCheckForUpdates)
                    .buttonStyle(.borderless)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("·")
                    .font(.system(size: 11))
                    .foregroundStyle(.quaternary)
            }
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var headerTint: Color {
        if store.summary.runningCount > 0 { return BuildState.running.tint }
        if store.summary.queuedCount > 0 { return BuildState.queued.tint }
        if store.summary.failedLatestProjects > 0 { return BuildState.failed.tint }
        return BuildState.succeeded.tint
    }

    private func count(for filter: BuildFilter) -> Int {
        switch filter {
        case .all: return store.builds.count
        case .active: return store.summary.activeCount
        case .failed: return store.builds.filter { $0.state == .failed }.count
        }
    }
}
