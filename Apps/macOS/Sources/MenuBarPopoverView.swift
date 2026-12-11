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
    @State private var liveHeight: CGFloat?
    @State private var dragStartHeight: CGFloat?
    @State private var isHoveringResizeHandle = false
    @State private var isCursorPushed = false

    private var effectivePopoverHeight: CGFloat {
        let raw = liveHeight ?? CGFloat(store.preferences.menuBarPopoverHeight)
        return clampedHeight(raw)
    }

    private func clampedHeight(_ candidate: CGFloat) -> CGFloat {
        let screenCap: CGFloat = {
            if let visibleHeight = NSScreen.main?.visibleFrame.height {
                return max(CGFloat(MonitorPreferences.minMenuBarPopoverHeight), visibleHeight - 64)
            }
            return CGFloat(MonitorPreferences.maxMenuBarPopoverHeight)
        }()
        let upper = min(CGFloat(MonitorPreferences.maxMenuBarPopoverHeight), screenCap)
        return min(upper, max(CGFloat(MonitorPreferences.minMenuBarPopoverHeight), candidate))
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Rectangle()
                .fill(BeaconTheme.hairline(for: colorScheme))
                .frame(height: 1)

            controlsArea

            if store.projectGroups.isEmpty {
                emptyState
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
                    onOpenSettings: onOpenSettings
                )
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
            if isCursorPushed {
                NSCursor.pop()
                isCursorPushed = false
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            HeaderFreshnessMark(
                summary: store.summary,
                fallbackState: headerStatusState,
                isAnimating: liveTick && fixedNow == nil && store.summary.activeCount > 0
            )

            VStack(alignment: .leading, spacing: 1) {
                Text("BuildBeacon")
                    .font(.system(size: 13, weight: .semibold))
                Text(store.summary.headline)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(
                        store.summary.isAllStale
                            ? BeaconTheme.queued
                            : (store.summary.activeCount > 0 ? headerTint : .secondary)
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
                EditorialSegmentedControl(
                    items: [
                        EditorialSegmentItem(value: BuildFilter.all, title: "All", count: store.builds.count),
                        EditorialSegmentItem(
                            value: BuildFilter.active,
                            title: "Active",
                            count: store.summary.activeCount,
                            dotTint: BeaconTheme.running
                        ),
                        EditorialSegmentItem(
                            value: BuildFilter.failed,
                            title: "Failed",
                            count: store.builds.filter { $0.state == .failed }.count,
                            dotTint: BeaconTheme.failed
                        )
                    ],
                    selection: $store.filter,
                    compact: true
                )
                Spacer(minLength: 0)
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
        let items = Array(group.builds.prefix(3))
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
        VStack(spacing: 10) {
            Image(systemName: store.isSearching ? "magnifyingglass" : (store.builds.isEmpty ? "cloud.fill" : "checkmark.circle.fill"))
                .font(.system(size: 26))
                .foregroundStyle(store.isSearching || store.builds.isEmpty ? Color.secondary : BuildState.succeeded.tint)
            Text(
                store.isSearching
                    ? "No matching projects"
                    : (store.builds.isEmpty ? "No Xcode Cloud builds discovered" : "All clear")
            )
            .font(.system(size: 13, weight: .semibold))
            Text(
                store.isSearching
                    ? "No project blocks match \"\(store.searchQuery)\"."
                    : (store.builds.isEmpty
                        ? "Connect a read-only App Store Connect API key or enable GitHub CLI mode in Settings."
                        : "Nothing currently matches this filter.")
            )
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 280)

            if store.isSearching {
                Button("Clear Search") { store.searchQuery = "" }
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
        .padding(.vertical, 32)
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
                .fill(Color.primary.opacity(isHoveringResizeHandle || dragStartHeight != nil ? 0.36 : 0.14))
                .frame(width: 34, height: 3.5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 11)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHoveringResizeHandle = hovering
            if hovering && !isCursorPushed {
                NSCursor.resizeUpDown.push()
                isCursorPushed = true
            } else if !hovering && dragStartHeight == nil && isCursorPushed {
                NSCursor.pop()
                isCursorPushed = false
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if dragStartHeight == nil {
                        dragStartHeight = effectivePopoverHeight
                    }
                    let base = dragStartHeight ?? effectivePopoverHeight
                    liveHeight = clampedHeight(base + value.translation.height)
                }
                .onEnded { value in
                    let base = dragStartHeight ?? effectivePopoverHeight
                    let finalHeight = clampedHeight(base + value.translation.height)
                    liveHeight = finalHeight
                    dragStartHeight = nil
                    if !isHoveringResizeHandle && isCursorPushed {
                        NSCursor.pop()
                        isCursorPushed = false
                    }
                    var updated = store.preferences
                    updated.menuBarPopoverHeight = Double(finalHeight.rounded())
                    store.savePreferences(updated)
                }
        )
        .onTapGesture(count: 2) {
            let resetHeight = CGFloat(MonitorPreferences.defaultMenuBarPopoverHeight)
            liveHeight = resetHeight
            var updated = store.preferences
            updated.menuBarPopoverHeight = MonitorPreferences.defaultMenuBarPopoverHeight
            store.savePreferences(updated)
        }
        .help("Drag to resize height · Double-click to reset")
    }

    private var headerStatusState: BuildState {
        if store.summary.runningCount > 0 { return .running }
        if store.summary.queuedCount > 0 { return .queued }
        if store.summary.failedLatestProjects > 0 { return .failed }
        return .succeeded
    }

    private var headerTint: Color {
        headerStatusState.tint
    }
}

/// Keeps the hosting `NSPopover`'s content view controller preferred size synced while resizing.
private struct PopoverPreferredSizeSync: NSViewRepresentable {
    let size: CGSize

    final class Coordinator {
        var lastAppliedSize: CGSize = .zero
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard !AppPresentationCoordinator.isRunningInPreview else { return }
        let coordinator = context.coordinator
        guard abs(coordinator.lastAppliedSize.height - size.height) > 0.5
            || abs(coordinator.lastAppliedSize.width - size.width) > 0.5 else {
            return
        }
        coordinator.lastAppliedSize = size
        DispatchQueue.main.async {
            guard let window = nsView.window,
                  String(describing: type(of: window)).contains("Popover"),
                  let controller = window.contentViewController else {
                return
            }
            controller.preferredContentSize = size
        }
    }
}
