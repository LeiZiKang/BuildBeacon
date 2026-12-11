import AppKit
import BuildBeaconCore
import Foundation

/// Resolves frontend website favicons / touch icons from local repositories or GitHub Pages URLs.
enum WebFaviconLookup {
    private static let localRelativePaths: [String] = [
        "public/apple-touch-icon.png",
        "public/favicon.png",
        "public/icon.png",
        "public/favicon.ico",
        "docs/apple-touch-icon.png",
        "docs/favicon.png",
        "docs/assets/app-icon.png",
        "docs/favicon.ico",
        "app/apple-icon.png",
        "app/icon.png",
        "src/app/icon.png",
        "static/apple-touch-icon.png",
        "static/favicon.png",
        "static/favicon.ico",
        "assets/favicon.png",
        "assets/app-icon.png",
        "favicon.png",
        "favicon.ico"
    ]

    /// Searches common frontend/docs directories inside a local repository for a favicon or web app icon.
    static func findLocalWebIconData(in repoURL: URL, fm: FileManager) -> Data? {
        for rel in localRelativePaths {
            let candidate = repoURL.appending(path: rel)
            guard fm.fileExists(atPath: candidate.path),
                  let data = try? Data(contentsOf: candidate),
                  isDecodableImageData(data) else {
                continue
            }
            return data
        }
        return nil
    }

    /// Generates candidate favicon URLs for a GitHub Pages repository (`gha:owner/repo`).
    static func githubPagesFaviconCandidates(for projectID: String) -> [URL] {
        let slug = GitHubActionsProvider.repoFullName(fromProjectID: projectID)
        let parts = slug.split(separator: "/").map(String.init)
        guard parts.count == 2 else { return [] }
        let owner = parts[0].lowercased()
        let repo = parts[1]

        let base: String
        if repo.lowercased() == "\(owner).github.io" {
            base = "https://\(owner).github.io"
        } else {
            base = "https://\(owner).github.io/\(repo)"
        }

        return [
            "\(base)/apple-touch-icon.png",
            "\(base)/favicon.png",
            "\(base)/assets/app-icon.png",
            "\(base)/favicon.ico"
        ].compactMap(URL.init(string:))
    }

    /// Fetches the first valid image from the supplied remote URLs.
    static func fetchFirstValidImage(from urls: [URL]) async -> Data? {
        for url in urls {
            var request = URLRequest(url: url)
            request.timeoutInterval = 5
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  isDecodableImageData(data) else {
                continue
            }
            return data
        }
        return nil
    }

    static func isDecodableImageData(_ data: Data) -> Bool {
        guard data.count >= 16 else { return false }
        // Reject HTML 404 pages masquerading as 200 responses.
        if let prefix = String(data: data.prefix(32), encoding: .utf8)?.lowercased(),
           prefix.contains("<!doctype") || prefix.contains("<html") {
            return false
        }
        return NSImage(data: data) != nil
    }
}
