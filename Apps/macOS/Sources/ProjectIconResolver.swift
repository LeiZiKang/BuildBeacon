import AppKit
import BuildBeaconCore
import Foundation
import Observation

/// Caches resolved app icons per project so Main Window and Popover cards render smoothly.
@MainActor
@Observable
final class ProjectIconStore {
    static let shared = ProjectIconStore()

    private(set) var icons: [String: NSImage] = [:]
    var customEmojis: [String: String] = [:]
    private var inFlight: Set<String> = []
    private var missed: Set<String> = []

    func icon(for projectID: String) -> NSImage? {
        icons[projectID]
    }

    func customEmoji(for projectID: String) -> String? {
        guard let raw = customEmojis[projectID]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        return raw
    }

    func syncCustomEmojis(_ map: [String: String]) {
        if customEmojis != map {
            customEmojis = map
        }
    }

    func resolveIfNeeded(for group: ProjectBuildGroup) {
        guard !AppPresentationCoordinator.isRunningInPreview else { return }
        let key = group.projectID
        guard icons[key] == nil, !inFlight.contains(key), !missed.contains(key) else { return }
        inFlight.insert(key)

        let candidates = Self.candidateNames(for: group)
        var remoteURLs: [URL] = []
        if let remoteURL = group.appIconURL {
            remoteURLs.append(remoteURL)
        }
        if group.primarySource == .githubActions {
            remoteURLs.append(contentsOf: WebFaviconLookup.githubPagesFaviconCandidates(for: group.projectID))
        }

        Task {
            let resolved = await ProjectIconLookup.resolve(candidates: candidates, remoteURLs: remoteURLs)
            self.inFlight.remove(key)
            if let image = resolved?.makeNSImage() {
                self.icons[key] = image
            } else {
                self.missed.insert(key)
            }
        }
    }

    func clearCache() {
        icons.removeAll()
        missed.removeAll()
    }

    static func candidateNames(for group: ProjectBuildGroup) -> [String] {
        var raw: [String] = [group.projectName]
        let stopWords: Set<String> = [
            "default", "archive", "build", "testflight", "release", "beta", "nightly",
            "ios", "macos", "watchos", "tvos", "visionos", "ci", "xcode", "cloud", "app"
        ]
        for build in group.builds {
            let segments = build.workflowName.split(separator: "|").map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            for segment in segments.prefix(2) {
                let firstWord = segment.split(separator: " ").first.map(String.init) ?? segment
                let normalized = normalize(firstWord)
                if normalized.count >= 3, !stopWords.contains(normalized) {
                    raw.append(firstWord)
                }
            }
        }

        var seen: Set<String> = []
        var result: [String] = []
        for item in raw {
            let norm = normalize(item)
            if norm.count >= 2, seen.insert(norm).inserted {
                result.append(norm)
            }
        }
        return result
    }

    nonisolated static func normalize(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

/// Sendable icon payload transferred from background filesystem/network discovery to the main actor.
private enum ResolvedIconPayload: Sendable {
    case imageData(Data)
    case appBundlePath(String)

    @MainActor
    func makeNSImage() -> NSImage? {
        switch self {
        case .imageData(let data):
            return NSImage(data: data)
        case .appBundlePath(let path):
            return NSWorkspace.shared.icon(forFile: path)
        }
    }
}

/// Performs non-blocking local & remote icon discovery off the main actor.
private enum ProjectIconLookup {
    static func resolve(candidates: [String], remoteURLs: [URL]) async -> ResolvedIconPayload? {
        if let local = await Task.detached(priority: .utility, operation: {
            findLocalIcon(candidates: candidates)
        }).value {
            return local
        }

        if let data = await WebFaviconLookup.fetchFirstValidImage(from: remoteURLs) {
            return .imageData(data)
        }

        return nil
    }

    private static func findLocalIcon(candidates: [String]) -> ResolvedIconPayload? {
        guard !candidates.isEmpty else { return nil }
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        // 1. Installed macOS apps in /Applications and ~/Applications.
        let appDirs = [URL(fileURLWithPath: "/Applications"), home.appending(path: "Applications")]
        for dir in appDirs {
            if let icon = findMatchingAppIcon(in: dir, candidates: candidates, fm: fm) {
                return icon
            }
        }

        // 2. Compiled macOS or iOS/watchOS simulator .app bundles inside Xcode DerivedData.
        let derivedData = home.appending(path: "Library/Developer/Xcode/DerivedData")
        if let icon = findIconInDerivedData(derivedData, candidates: candidates, fm: fm) {
            return icon
        }

        // 3. Source AppIcon.appiconset PNGs inside standard developer workspace directories.
        let devRoots = [
            home.appending(path: "Developer"),
            home.appending(path: "Projects"),
            home.appending(path: "Code"),
            home.appending(path: "Coding/developing"),
            home.appending(path: "Coding"),
            home.appending(path: "Workspace"),
            home.appending(path: "src")
        ]
        for root in devRoots where fm.fileExists(atPath: root.path) {
            if let icon = findIconInDevRoot(root, candidates: candidates, fm: fm) {
                return icon
            }
        }

        return nil
    }

    private static func findMatchingAppIcon(in directory: URL, candidates: [String], fm: FileManager) -> ResolvedIconPayload? {
        guard let entries = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return nil }

        for entry in entries where entry.pathExtension == "app" {
            let stem = ProjectIconStore.normalize(entry.deletingPathExtension().lastPathComponent)
            if matchesAnyCandidate(stem, candidates: candidates),
               let icon = extractIcon(fromAppBundle: entry, fm: fm) {
                return icon
            }
        }
        return nil
    }

    private static func findIconInDerivedData(_ root: URL, candidates: [String], fm: FileManager) -> ResolvedIconPayload? {
        guard let folders = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        let matchingFolders = folders.filter { folder in
            let prefix = folder.lastPathComponent.split(separator: "-").first.map(String.init) ?? folder.lastPathComponent
            return matchesAnyCandidate(ProjectIconStore.normalize(prefix), candidates: candidates)
        }.sorted { lhs, rhs in
            let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lDate > rDate
        }

        for folder in matchingFolders {
            let productsDir = folder.appending(path: "Build/Products")
            guard let configs = try? fm.contentsOfDirectory(
                at: productsDir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for config in configs {
                guard let apps = try? fm.contentsOfDirectory(
                    at: config,
                    includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles]
                ) else { continue }

                for app in apps where app.pathExtension == "app" {
                    let name = app.deletingPathExtension().lastPathComponent
                    if name.lowercased().contains("uitests") || name.lowercased().contains("tests") { continue }
                    if let icon = extractIcon(fromAppBundle: app, fm: fm) {
                        return icon
                    }
                }
            }
        }
        return nil
    }

    private static func extractIcon(fromAppBundle appURL: URL, fm: FileManager) -> ResolvedIconPayload? {
        // macOS .app bundle: direct AppIcon.icns or first .icns resource.
        let macResources = appURL.appending(path: "Contents/Resources")
        let directICNS = macResources.appending(path: "AppIcon.icns")
        if fm.fileExists(atPath: directICNS.path), let data = try? Data(contentsOf: directICNS), !data.isEmpty {
            return .imageData(data)
        }
        if let macEntries = try? fm.contentsOfDirectory(at: macResources, includingPropertiesForKeys: nil) {
            if let icns = macEntries.first(where: { $0.pathExtension == "icns" }),
               let data = try? Data(contentsOf: icns), !data.isEmpty {
                return .imageData(data)
            }
        }

        // iOS / watchOS simulator .app bundle: compiled AppIcon*.png files in bundle root.
        if let rootEntries = try? fm.contentsOfDirectory(
            at: appURL,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) {
            let pngs = rootEntries.filter {
                $0.pathExtension.lowercased() == "png" && $0.lastPathComponent.lowercased().contains("appicon")
            }.sorted { lhs, rhs in
                let lSize = (try? lhs.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                let rSize = (try? rhs.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                return lSize > rSize
            }
            for png in pngs {
                if let data = try? Data(contentsOf: png), !data.isEmpty {
                    return .imageData(data)
                }
            }
        }

        // macOS app whose icon lives only in Assets.car.
        if fm.fileExists(atPath: macResources.appending(path: "Assets.car").path) {
            return .appBundlePath(appURL.path)
        }

        return nil
    }

    private static func findIconInDevRoot(_ root: URL, candidates: [String], fm: FileManager) -> ResolvedIconPayload? {
        guard let repos = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        for repo in repos {
            guard (try? repo.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            let folderNorm = ProjectIconStore.normalize(repo.lastPathComponent)
            var matched = matchesAnyCandidate(folderNorm, candidates: candidates)

            if !matched,
               let topItems = try? fm.contentsOfDirectory(at: repo, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                matched = topItems.contains { item in
                    let ext = item.pathExtension
                    guard ext == "xcodeproj" || ext == "xcworkspace" else { return false }
                    let stem = ProjectIconStore.normalize(item.deletingPathExtension().lastPathComponent)
                    return matchesAnyCandidate(stem, candidates: candidates)
                }
            }

            if matched {
                if let icon = findLargestAppIconPNG(in: repo, fm: fm) {
                    return icon
                }
                if let webData = WebFaviconLookup.findLocalWebIconData(in: repo, fm: fm) {
                    return .imageData(webData)
                }
            }
        }
        return nil
    }

    private static func findLargestAppIconPNG(in repoURL: URL, fm: FileManager) -> ResolvedIconPayload? {
        let skippedDirs: Set<String> = [".git", ".build", ".claude", "DerivedData", "node_modules", "Pods", "build", "dist"]
        guard let enumerator = fm.enumerator(
            at: repoURL,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        var bestPNG: (url: URL, size: Int)?

        for case let url as URL in enumerator {
            let name = url.lastPathComponent
            if skippedDirs.contains(name) {
                enumerator.skipDescendants()
                continue
            }
            if name.hasSuffix(".appiconset") {
                if let files = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.fileSizeKey]) {
                    for file in files where file.pathExtension.lowercased() == "png" {
                        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                        if bestPNG == nil || size > (bestPNG?.size ?? 0) {
                            bestPNG = (file, size)
                        }
                    }
                }
                enumerator.skipDescendants()
            }
        }

        if let bestURL = bestPNG?.url, let data = try? Data(contentsOf: bestURL), !data.isEmpty {
            return .imageData(data)
        }
        return nil
    }

    private static func matchesAnyCandidate(_ target: String, candidates: [String]) -> Bool {
        guard !target.isEmpty else { return false }
        return candidates.contains { candidate in
            target == candidate || target.contains(candidate) || candidate.contains(target)
        }
    }
}
