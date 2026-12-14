import BuildBeaconCore
import SwiftUI

struct BuildFilterSegments: View {
    @Bindable var store: BuildMonitorStore
    var compact = false

    var body: some View {
        EditorialSegmentedControl(
            items: BuildFilter.allCases.map { tab in
                EditorialSegmentItem(
                    value: tab, title: tab.title, count: store.filteredBuilds(for: tab).count,
                    dotTint: tab == .all ? nil : (tab == .active ? BeaconTheme.running : BeaconTheme.failed)
                )
            },
            selection: $store.filter,
            compact: compact
        )
        .fixedSize()
    }
}

struct ProjectFilterButton: View {
    let store: BuildMonitorStore
    @State private var presented = false

    var body: some View {
        let count = store.selectedProjectIDs.count
        EditorialIconButton(
            systemName: count == 0 ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill",
            isActive: count > 0, activeTint: BeaconTheme.running,
            helpText: count == 0 ? "Filter by Project" : "Filtering by \(count) \(count == 1 ? "project" : "projects")"
        ) { presented.toggle() }
        .overlay(alignment: .topTrailing) {
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 3)
                    .frame(minWidth: 13, minHeight: 13)
                    .background(BeaconTheme.running, in: Capsule())
                    .offset(x: 4, y: -4)
                    .allowsHitTesting(false)
            }
        }
        .popover(isPresented: $presented, arrowEdge: .bottom) {
            ProjectFilterPopover(store: store)
        }
    }
}

/// The menu bar embeds this list directly, so a click never opens a second popover.
struct ProjectFilterPopover: View {
    let store: BuildMonitorStore
    var inline = false
    var listHeight: CGFloat = 130
    @State private var query = ""

    var body: some View {
        let projects = store.availableProjects
        let searchable = !inline && projects.count > 6
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = !searchable || term.isEmpty ? projects : projects.filter {
            $0.projectName.localizedCaseInsensitiveContains(term)
                || $0.primarySource.shortBadgeLabel.localizedCaseInsensitiveContains(term)
        }
        VStack(spacing: 6) {
            HStack {
                Text("Filter Projects").font(.system(size: 12, weight: .semibold))
                Spacer()
                if store.isFilteringProjects {
                    Button("Clear", action: store.clearProjectFilter)
                }
            }
            if searchable {
                TextField("Find a project", text: $query)
                    .textFieldStyle(.roundedBorder)
            }
            if matches.isEmpty {
                Text(projects.isEmpty ? "No projects yet" : "No matching projects")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matches) { project in
                            row(project)
                        }
                    }
                }
                .frame(height: min(CGFloat(matches.count) * 26, inline ? listHeight : 246))
                .scrollBounceBehavior(.basedOnSize)
            }
            Divider()
            if !inline {
                let active = projects.filter { $0.activeCount > 0 }
                HStack {
                    Button("All Projects", action: store.clearProjectFilter)
                    Spacer()
                    Button("Active Only") { store.setProjectFilter(Set(active.map(\.id))) }
                        .disabled(active.isEmpty)
                }
            }
        }
        .font(.system(size: 11, weight: .medium))
        .buttonStyle(.borderless)
        .padding(.horizontal, inline ? 16 : 12)
        .padding(.vertical, inline ? 6 : 10)
        .frame(width: inline ? nil : 272)
        .frame(maxHeight: inline ? 180 : 360)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ group: ProjectBuildGroup) -> some View {
        let selected = store.selectedProjectIDs.contains(group.id)
        return Button {
            store.toggleProjectFilter(group.id)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? BeaconTheme.running : Color.secondary.opacity(0.45))
                ProjectIconView(group: group, size: 16)
                Text(group.projectName).lineLimit(1)
                ProviderSourceBadge(source: group.primarySource, size: 13)
                Spacer(minLength: 2)
                if group.activeCount > 0 || group.hasFailure {
                    Circle().fill(group.activeCount > 0 ? BeaconTheme.running : BeaconTheme.failed)
                        .frame(width: 6, height: 6)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 2)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(group.projectName), \(group.primarySource.shortBadgeLabel)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help("\(group.projectName) · \(group.primarySource.shortBadgeLabel)")
    }
}

struct ProjectFilterChips: View {
    let store: BuildMonitorStore
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(store.selectedProjects) { group in
                        HStack(spacing: 5) {
                            ProjectIconView(group: group, size: 13)
                            Text(group.projectName).lineLimit(1)
                            ProviderSourceBadge(source: group.primarySource, size: 11)
                            Button { store.toggleProjectFilter(group.id) } label: {
                                Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(group.projectName), \(group.primarySource.shortBadgeLabel)")
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BeaconTheme.cardSurface(for: scheme), in: Capsule())
                        .overlay(Capsule().strokeBorder(BeaconTheme.hairline(for: scheme)))
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Button("Clear", action: store.clearProjectFilter).buttonStyle(.borderless)
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
    }
}

struct ProjectFilterPill: View {
    let store: BuildMonitorStore
    @Binding var expanded: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let count = store.selectedProjectIDs.count
        HStack(spacing: 4) {
            Button {
                withAnimation(.easeOut(duration: 0.14)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    if count == 1, let group = store.selectedProjects.first {
                        ProjectIconView(group: group, size: 12)
                        Text(group.projectName).lineLimit(1)
                        ProviderSourceBadge(source: group.primarySource, size: 11)
                    } else {
                        Image(systemName: "line.3.horizontal.decrease")
                        Text(count == 0 ? "Projects" : "\(count) projects").lineLimit(1)
                    }
                }
                .frame(height: 23)
                .contentShape(Rectangle())
            }
            .help("Filter by Project")
            if count > 0 && !expanded {
                Button(action: store.clearProjectFilter) {
                    Image(systemName: "xmark.circle.fill")
                }
                .accessibilityLabel("Clear Project Filter")
            }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(count > 0 ? BeaconTheme.running : Color.secondary)
        .padding(.horizontal, 7)
        .background(count > 0 ? BeaconTheme.running.opacity(0.14) : BeaconTheme.segmentedTrack(for: scheme),
                    in: RoundedRectangle(cornerRadius: 6))
    }
}
