import AppKit
import SwiftUI

/// Commercial-grade Sparkle 2 Updates tab for Settings.
struct UpdatesSettingsTab: View {
    @Bindable var updater: SparkleUpdater
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    appIconTile
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("BuildBeacon")
                                .font(.system(size: 15, weight: .bold))
                            Text(updater.currentVersionDisplay)
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                        Text(lastCheckedCaption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Check Now") {
                        updater.checkForUpdates()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(!updater.canCheckForUpdates)
                }
                .padding(.vertical, 4)
            } header: {
                Text("Installed Version")
            }

            Section {
                Toggle(
                    "Automatically check for updates (every 6 hours)",
                    isOn: $updater.automaticallyChecksForUpdates
                )
                Toggle(
                    "Automatically download updates in the background",
                    isOn: $updater.automaticallyDownloadsUpdates
                )
                .disabled(!updater.automaticallyChecksForUpdates)
            } header: {
                Text("Sparkle Auto-Update")
            } footer: {
                Text("Updates are delivered over HTTPS from GitHub Pages (appcast.xml) and GitHub Releases, verified with an embedded Ed25519 signature before installation.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Release Channel") {
                HStack {
                    Text("Feed")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(SparkleUpdater.appcastURLString)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                HStack(spacing: 12) {
                    Button("Release Notes") {
                        openURL(SparkleUpdater.changelogURL)
                    }
                    Button("GitHub Releases") {
                        openURL(SparkleUpdater.releasesURL)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var appIconTile: some View {
        if let icon = NSApp?.applicationIconImage {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.accentColor.opacity(0.18))
                .frame(width: 48, height: 48)
                .overlay {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
        }
    }

    private var lastCheckedCaption: String {
        if let date = updater.lastUpdateCheckDate {
            return "Last checked \(date.formatted(date: .abbreviated, time: .shortened))"
        }
        return updater.automaticallyChecksForUpdates ? "Automatic checks enabled via Sparkle 2" : "Automatic checks disabled"
    }
}

#Preview("Settings · Updates (Sparkle)") {
    UpdatesSettingsTab(updater: SparkleUpdater(isPreview: true))
        .frame(width: 580, height: 520)
}
