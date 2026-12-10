import BuildBeaconCore
import SwiftUI

/// Displays every Xcode Cloud product discovered by the configured App Store Connect API key.
struct ASCProjectsSection: View {
    @Bindable var store: BuildMonitorStore
    let draftCredentials: ASCCredentials

    private var trackedGroupsByID: [String: ProjectBuildGroup] {
        Dictionary(
            uniqueKeysWithValues: ProjectBuildGroup.group(store.builds).map { ($0.projectID, $0) }
        )
    }

    var body: some View {
        Section {
            if store.isLoadingASCProducts {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Loading projects from App Store Connect…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } else if let error = store.ascProductsError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(BeaconTheme.queued)
            } else if !store.ascProducts.isEmpty {
                ForEach(store.ascProducts) { product in
                    productRow(product)
                }
            } else if store.hasASCCredentials {
                Text("No Xcode Cloud products found for this API key yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Test or save an App Store Connect API key above to list all Xcode Cloud projects covered by your key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            HStack {
                Text(headerTitle)
                Spacer()
                if store.hasASCCredentials || draftCredentials.isComplete {
                    Button {
                        Task {
                            let creds = draftCredentials.isComplete ? draftCredentials : nil
                            await store.loadASCProducts(using: creds)
                        }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                    .disabled(store.isLoadingASCProducts)
                    .help("Reload Xcode Cloud projects from App Store Connect")
                }
            }
        }
    }

    private var headerTitle: String {
        store.ascProducts.isEmpty
            ? "Discovered Projects"
            : "Discovered Projects (\(store.ascProducts.count))"
    }

    private func productRow(_ product: ASCProduct) -> some View {
        let group = trackedGroupsByID[product.id]
        return HStack(spacing: 10) {
            if let group {
                ProjectIconView(group: group, size: 22)
            } else {
                Image(systemName: "app.dashed")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text(product.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Text(subtitle(for: product, group: group))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let latest = group?.latestBuild {
                MinimalStatusMark(state: latest.state)
            } else {
                Text("Connected")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 1)
    }

    private func subtitle(for product: ASCProduct, group: ProjectBuildGroup?) -> String {
        guard let group else {
            return "Xcode Cloud product · No recent runs"
        }
        let count = group.builds.count
        let runLabel = count == 1 ? "1 recent run" : "\(count) recent runs"
        if group.activeCount > 0 {
            return "\(group.primaryBranch) · \(group.activeCount) active · \(runLabel)"
        }
        return "\(group.primaryBranch) · \(runLabel)"
    }
}
