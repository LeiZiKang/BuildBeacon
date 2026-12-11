import Foundation

/// Pure in-memory demo datasets using fictional open-source app names for previews and testing.
public enum SampleBuildFixtures {
    public static func activeBoard(now: Date = Date()) -> [CloudBuildRun] {
        [
            CloudBuildRun(
                id: "run-kestrel-42",
                projectID: "proj-kestrel",
                projectName: "Kestrel Notes",
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 42,
                state: .running,
                branch: "main",
                commitSHA: "a91f4c2e",
                commitMessage: "Improve markdown table sync and keyboard shortcuts",
                startedAt: now.addingTimeInterval(-214),
                createdAt: now.addingTimeInterval(-230),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-pebble-19",
                projectID: "proj-pebble",
                projectName: "Pebble Timer",
                workflowName: "Default | iOS + watchOS",
                buildNumber: 19,
                state: .running,
                branch: "release/1.4",
                commitSHA: "3c80be11",
                commitMessage: "Add Live Activity countdown tint and watch complication",
                startedAt: now.addingTimeInterval(-88),
                createdAt: now.addingTimeInterval(-102),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-harbor-87",
                projectID: "proj-harbor",
                projectName: "Harbor Weather",
                workflowName: "Nightly Beta",
                buildNumber: 87,
                state: .queued,
                branch: "main",
                commitSHA: "f12d9a04",
                commitMessage: "Refine precipitation radar caching window",
                createdAt: now.addingTimeInterval(-24),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-loom-15",
                projectID: "proj-loom",
                projectName: "Loom Camera",
                workflowName: "Release Candidate",
                buildNumber: 15,
                state: .failed,
                branch: "feat/raw-lut",
                commitSHA: "7e02b5a9",
                commitMessage: "Metal LUT pipeline shader compilation fix",
                startedAt: now.addingTimeInterval(-1980),
                finishedAt: now.addingTimeInterval(-1720),
                createdAt: now.addingTimeInterval(-2000),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect,
                failureSummary: "LUTPipeline.swift:142 — Cannot find 'MTLCompileOptions' in scope (+1 more)"
            ),
            CloudBuildRun(
                id: "run-kestrel-41",
                projectID: "proj-kestrel",
                projectName: "Kestrel Notes",
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 41,
                state: .succeeded,
                branch: "main",
                commitSHA: "61b8d30f",
                commitMessage: "Fix iCloud merge conflict badge layout",
                startedAt: now.addingTimeInterval(-5400),
                finishedAt: now.addingTimeInterval(-5012),
                createdAt: now.addingTimeInterval(-5420),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-drift-108",
                projectID: "proj-drift",
                projectName: "Drift Audio",
                workflowName: "macOS Direct Release",
                buildNumber: 108,
                state: .succeeded,
                branch: "main",
                commitSHA: "9a4c1d7e",
                commitMessage: "Lower AUv3 buffer latency on Apple Silicon",
                startedAt: now.addingTimeInterval(-9100),
                finishedAt: now.addingTimeInterval(-8650),
                createdAt: now.addingTimeInterval(-9120),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .githubChecks
            )
        ]
    }

    public static func allClearBoard(now: Date = Date()) -> [CloudBuildRun] {
        activeBoard(now: now).filter { $0.state == .succeeded }
    }

    /// Rich multi-run history fixture for Xcode Previews and unit tests.
    public static func projectHistory(
        projectID: String = "proj-kestrel",
        projectName: String = "Kestrel Notes",
        now: Date = Date()
    ) -> [CloudBuildRun] {
        [
            CloudBuildRun(
                id: "run-kestrel-42",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 42,
                state: .running,
                branch: "main",
                commitSHA: "a91f4c2e",
                commitMessage: "Improve markdown table sync and keyboard shortcuts",
                startedAt: now.addingTimeInterval(-214),
                createdAt: now.addingTimeInterval(-230),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "run-kestrel-41",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 41,
                state: .succeeded,
                branch: "main",
                commitSHA: "61b8d30f",
                commitMessage: "Fix iCloud merge conflict badge layout",
                startedAt: now.addingTimeInterval(-5400),
                finishedAt: now.addingTimeInterval(-5012),
                createdAt: now.addingTimeInterval(-5420),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "hist-40",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - macOS",
                buildNumber: 40,
                state: .succeeded,
                branch: "main",
                commitSHA: "4b91de20",
                commitMessage: "Refine split view sidebar material and focus ring",
                startedAt: now.addingTimeInterval(-18_200),
                finishedAt: now.addingTimeInterval(-17_910),
                createdAt: now.addingTimeInterval(-18_230),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "hist-39",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 39,
                state: .failed,
                branch: "feat/editor-tables",
                commitSHA: "9c04fa18",
                commitMessage: "Add column resize gesture recognizer to table view",
                startedAt: now.addingTimeInterval(-42_000),
                finishedAt: now.addingTimeInterval(-41_745),
                createdAt: now.addingTimeInterval(-42_050),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect,
                failureSummary: "TableResizeController.swift:88 — Type 'CGFloat' has no member 'clamped(to:)'"
            ),
            CloudBuildRun(
                id: "hist-38",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 38,
                state: .succeeded,
                branch: "main",
                commitSHA: "2f77c88a",
                commitMessage: "Reduce SwiftData fetch batch overhead on launch",
                startedAt: now.addingTimeInterval(-86_400),
                finishedAt: now.addingTimeInterval(-86_080),
                createdAt: now.addingTimeInterval(-86_440),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "hist-37",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - macOS",
                buildNumber: 37,
                state: .succeeded,
                branch: "main",
                commitSHA: "8d11e02b",
                commitMessage: "Add Quick Open command palette shortcut",
                startedAt: now.addingTimeInterval(-142_000),
                finishedAt: now.addingTimeInterval(-141_690),
                createdAt: now.addingTimeInterval(-142_030),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "hist-36",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Nightly Beta",
                buildNumber: 36,
                state: .canceled,
                branch: "release/2.1",
                commitSHA: "5a20f9c1",
                commitMessage: "Bump release candidate version string",
                startedAt: now.addingTimeInterval(-210_000),
                finishedAt: now.addingTimeInterval(-209_910),
                createdAt: now.addingTimeInterval(-210_020),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            ),
            CloudBuildRun(
                id: "hist-35",
                projectID: projectID,
                projectName: projectName,
                workflowName: "Archive - iOS & TestFlight",
                buildNumber: 35,
                state: .succeeded,
                branch: "main",
                commitSHA: "1e88b43d",
                commitMessage: "Polish dark mode syntax highlighting contrast",
                startedAt: now.addingTimeInterval(-290_000),
                finishedAt: now.addingTimeInterval(-289_650),
                createdAt: now.addingTimeInterval(-290_040),
                webURL: URL(string: "https://appstoreconnect.apple.com"),
                source: .appStoreConnect
            )
        ]
    }
}
