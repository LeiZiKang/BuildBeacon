import AppKit
import BuildBeaconCore
import SwiftUI

/// Compact Editorial macOS menu bar popover sharing the Main Window's restrained visual language.
struct MenuBarPopoverView: View {
    @Bindable var store: BuildMonitorStore
    var liveTick: Bool = true
    var fixedNow: Date? = nil
    var onOpenMainWindow: () -> Void
    var onSelectProject: ((String) -> Void)? = nil
    var onOpenSettings: () -> Void
    var onCheckForUpdates: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var showsBudget = false
    @State var isTrayExpanded = false
    @GestureState private var heightDelta: CGFloat = 0
    @State private var isHoveringResizeHandle = false

    private var effectivePopoverHeight: CGFloat {
        let raw = PopoverSizing.clampedHeight(CGFloat(store.preferences.menuBarPopoverHeight)) + heightDelta
        return PopoverSizing.clampedHeight(raw)
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

            if showsBudget, let budget = store.computeBudget,
               store.hasASCCredentials, store.preferences.showComputeBudget {
                Button("Back to Builds") { showsBudget = false }
                    .buttonStyle(.borderless)
                    .padding(.top, 6)
                ScrollView {
                    ComputeBudgetPopoverContent(
                        budget: budget, isRefreshing: store.isRefreshingBudget,
                        onRefresh: { Task { await store.refreshComputeBudget(force: true) } },
                        onCalibrate: { store.calibrateComputeBudget(realUsedInput: $0) },
                        onResetCalibration: { store.resetComputeCalibration() },
                        onOpenSettings: onOpenSettings, onDismiss: { showsBudget = false }
                    )
                }
            } else {
                buildsContent
            }

            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)
            footerBar
            resizeHandleBar
        }
        .frame(width: 396, height: effectivePopoverHeight)
        .background(BeaconTheme.canvasBackground(for: colorScheme))
        .background(PopoverPreferredSizeSync(size: CGSize(width: 396, height: effectivePopoverHeight)))
        .onDisappear {
            isHoveringResizeHandle = false
            isTrayExpanded = false
            showsBudget = false
        }
    }

    private var trayListHeight: CGFloat {
        let reserved: CGFloat = store.lastError == nil ? 276 : 312
        return min(130, max(26, effectivePopoverHeight - reserved))
    }

    @ViewBuilder
    private var buildsContent: some View {
        controlsArea

        if isTrayExpanded {
            ProjectFilterPopover(store: store, inline: true, listHeight: trayListHeight)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }

        if store.projectGroups.isEmpty {
            ScrollView {
                emptyState
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(store.projectGroups) { group in
                        projectSection(group)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }

        if let error = store.lastError {
            errorBanner(error)
        }

        if store.preferences.showComputeBudget,
           store.hasASCCredentials,
           let budget = store.computeBudget {
            ComputeBudgetStrip(
                budget: budget,
                isRefreshing: store.isRefreshingBudget,
                compact: true,
                onRefresh: { Task { await store.refreshComputeBudget(force: true) } },
                onCalibrate: { store.calibrateComputeBudget(realUsedInput: $0) },
                onResetCalibration: { store.resetComputeCalibration() },
                onOpenSettings: onOpenSettings,
                onShowInline: { showsBudget = true }
            )
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            HeaderFreshnessMark(
                summary: store.listSummary,
                fallbackState: headerStatusState,
                isAnimating: liveTick && fixedNow == nil && store.listSummary.activeCount > 0
            )

            VStack(alignment: .leading, spacing: 1) {
                Text("BuildBeacon")
                    .font(.system(size: 13, weight: .semibold))
                Text(store.listSummary.headline)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(
                        store.listSummary.isAllStale
                            ? BeaconTheme.queued
                            : (store.listSummary.activeCount > 0 ? headerTint : .secondary)
                    )
                    .monospacedDigit()
            }

            Spacer(minLength: 6)

            HStack(spacing: 4) {
                EditorialIconButton(
                    systemName: "arrow.clockwise",
                    helpText: "Refresh now"
                ) {
                    Task { await store.refresh() }
                }
                .disabled(store.isRefreshing)

                EditorialIconButton(
                    systemName: "macwindow",
                    helpText: "Open Main Window",
                    action: onOpenMainWindow
                )

                EditorialIconButton(
                    systemName: "gearshape",
                    helpText: "Settings",
                    action: onOpenSettings
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var controlsArea: some View {
        VStack(spacing: 8) {
            HStack {
                BuildFilterSegments(store: store, compact: true)
                Spacer(minLength: 0)
                ProjectFilterPill(store: store, expanded: $isTrayExpanded)
            }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                TextField("Filter projects or workflows…", text: $store.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if store.isSearching {
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(BeaconTheme.cardSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75)
            )
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private func projectSection(_ group: ProjectBuildGroup) -> some View {
        let items = group.builds
        let freshness = store.freshness(for: group.projectID)
        let isStale = freshness?.isStale == true
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                if let onSelectProject {
                    onSelectProject(group.projectID)
                } else {
                    onOpenMainWindow()
                }
            } label: {
                HStack(spacing: 7) {
                    ProjectIconView(group: group, size: 17)
                        .opacity(isStale ? 0.72 : 1.0)
                    Text(group.projectName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary.opacity(isStale ? 0.78 : 0.92))
                        .lineLimit(1)
                    ProviderSourceBadge(source: group.primarySource, size: 13.5)
                        .opacity(isStale ? 0.72 : 1.0)
                    Text(group.primaryBranch)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    ProjectFreshnessLabel(
                        freshness: freshness,
                        liveTick: liveTick,
                        fixedNow: fixedNow,
                        compact: true
                    )
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Inspect \(group.projectName) run history")

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, build in
                    BuildRowView(
                        build: build,
                        projectName: group.projectName,
                        watchedBy: store.matchingWatches(for: build).map(\.agentLabel),
                        isStale: isStale,
                        liveTick: liveTick,
                        fixedNow: fixedNow
                    ) { url in
                        openURL(url)
                    }
                    if idx < items.count - 1 {
                        Rectangle()
                            .fill(BeaconTheme.hairline(for: colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 40)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(BeaconTheme.cardSurface(for: colorScheme))
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75)
            )
        }
    }

    private var emptyState: some View {
        let tight = isTrayExpanded && effectivePopoverHeight < 420
        let layout = tight ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 10))
        return layout {
            Text(store.hasFilters ? "No Matching Builds" : "No Builds Discovered")
                .font(.system(size: 13, weight: .semibold))
            HStack {
                if store.hasFilters {
                    if store.isFilteringProjects && !tight {
                        Button("Clear Project Filter", action: store.clearProjectFilter)
                    }
                    Button("Show All", action: store.showAllBuilds)
                } else {
                    Button("Open Settings", action: onOpenSettings)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, tight ? 3 : 12)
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
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(BuildState.queued.tint.opacity(0.09))
    }

    private var footerBar: some View {
        HStack {
            if let updated = store.lastUpdated {
                Text("Updated \(RelativeBuildTime.string(for: updated, now: fixedNow ?? Date()))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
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

    private var resizeHandleBar: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(isHoveringResizeHandle || heightDelta != 0 ? 0.36 : 0.14))
                .frame(width: 34, height: 3.5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 11)
        .contentShape(Rectangle())
        .background(ResizeCursorRegion())
        .onHover { isHoveringResizeHandle = $0 }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .updating($heightDelta) { value, delta, _ in delta = value.translation.height }
                .onEnded { value in
                    var updated = store.preferences
                    let height = PopoverSizing.clampedHeight(CGFloat(updated.menuBarPopoverHeight)) + value.translation.height
                    updated.menuBarPopoverHeight = Double(PopoverSizing.clampedHeight(height).rounded())
                    store.savePreferences(updated)
                }
        )
        .onTapGesture(count: 2) {
            var updated = store.preferences
            updated.menuBarPopoverHeight = MonitorPreferences.defaultMenuBarPopoverHeight
            store.savePreferences(updated)
        }
        .help("Drag to resize height · Double-click to reset")
    }

    private var headerStatusState: BuildState {
        if store.listSummary.runningCount > 0 { return .running }
        if store.listSummary.queuedCount > 0 { return .queued }
        if store.listSummary.failedLatestProjects > 0 { return .failed }
        return .succeeded
    }

    private var headerTint: Color {
        headerStatusState.tint
    }
}
