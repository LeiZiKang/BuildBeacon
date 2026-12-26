import AppKit
import Combine
import Foundation
import Observation
import Sparkle

/// Wraps Sparkle 2's SPUStandardUpdaterController with Preview safety and 6-hour quiet check cadence.
@MainActor
@Observable
final class SparkleUpdater {
    var canCheckForUpdates: Bool
    var automaticallyChecksForUpdates: Bool {
        didSet {
            if let updater = updaterController?.updater, updater.automaticallyChecksForUpdates != automaticallyChecksForUpdates {
                updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
            }
        }
    }
    var automaticallyDownloadsUpdates: Bool {
        didSet {
            if let updater = updaterController?.updater, updater.automaticallyDownloadsUpdates != automaticallyDownloadsUpdates {
                updater.automaticallyDownloadsUpdates = automaticallyDownloadsUpdates
            }
        }
    }
    var lastUpdateCheckDate: Date?

    @ObservationIgnored private let updaterController: SPUStandardUpdaterController?
    @ObservationIgnored private var cancellables: Set<AnyCancellable>

    static let appcastURLString = "https://leizikang.github.io/BuildBeacon/appcast.xml"
    static let releasesURL = URL(string: "https://github.com/LeiZiKang/BuildBeacon/releases")!
    static let changelogURL = URL(string: "https://github.com/LeiZiKang/BuildBeacon/blob/main/CHANGELOG.md")!

    init(isPreview: Bool = AppPresentationCoordinator.isRunningInPreview) {
        self.cancellables = []
        if isPreview {
            self.updaterController = nil
            self.canCheckForUpdates = true
            self.automaticallyChecksForUpdates = true
            self.automaticallyDownloadsUpdates = false
            self.lastUpdateCheckDate = Date(timeIntervalSince1970: 1_765_000_000 - 1800)
            return
        }

        let controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        self.updaterController = controller
        let updater = controller.updater
        self.canCheckForUpdates = updater.canCheckForUpdates
        self.automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
        self.automaticallyDownloadsUpdates = updater.automaticallyDownloadsUpdates
        self.lastUpdateCheckDate = updater.lastUpdateCheckDate

        updater.publisher(for: \.automaticallyChecksForUpdates, options: [.new])
            .merge(with: updater.publisher(for: \.automaticallyDownloadsUpdates, options: [.new]))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                // Read both current values so a queued notification cannot undo a newer toggle.
                guard let self, let updater = self.updaterController?.updater else { return }
                self.automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
                self.automaticallyDownloadsUpdates = updater.automaticallyDownloadsUpdates
            }
            .store(in: &cancellables)

        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.canCheckForUpdates = value
            }
            .store(in: &cancellables)

        updater.publisher(for: \.lastUpdateCheckDate)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.lastUpdateCheckDate = value
            }
            .store(in: &cancellables)
    }

    func checkForUpdates() {
        guard let controller = updaterController else { return }
        NSApp?.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    var currentVersionDisplay: String {
        let info = Bundle.main.infoDictionary
        let short = (info?["CFBundleShortVersionString"] as? String) ?? "0.4.0"
        let build = (info?["CFBundleVersion"] as? String) ?? "5"
        return "v\(short) (build \(build))"
    }
}
