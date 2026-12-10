# Changelog

All notable changes to BuildBeacon are documented in this file.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [0.3.1] — 2026-12-10

### Fixed
- **Xcode Cloud Queued `check-suites` Visibility**: `GitHubChecksProvider` now inspects `commits/<branch>/check-suites` alongside `check-runs` so newly queued Xcode Cloud builds appear immediately as `Queued` instead of disappearing from the dashboard, enriches check-runs with commit messages, and falls back to the previous 2 commits if HEAD has no Xcode Cloud checks.
- **Single-Instance Guard**: Prevented multiple `BuildBeacon` instances (Debug + Release) from racing to poll and overwrite `~/.buildbeacon/state.json` by activating the existing instance and exiting cleanly on launch.
- **Xcode 16.4 Strict Concurrency**: Transferred `Sendable` icon payloads (`Data` / bundle path) across actor boundaries in `ProjectIconResolver` so CI builds pass cleanly on both Xcode 16.4 and newer Xcode releases.

## [0.3.0] — 2026-12-10

### Added
- **Per-Project App Icons**: Automatically resolves and caches each tracked project's real macOS/iOS App Icon from installed apps, Xcode DerivedData builds, local `AppIcon.appiconset` assets, or App Store Connect `iconAssetToken`, with a crisp squircle monogram fallback.
- **Instant Project Block Search**: Native macOS toolbar `.searchable` (`⌘F`) in the Main Window and compact search field in the Menu Bar popover filtering by project name, workflow, branch, commit SHA, message, or watching agent label.
- **Unified Local + Public CI/CD**: Added `scripts/ship.sh` to bump version, run tests, refresh update-cadence charts, rebuild/install local `/Applications/BuildBeacon.app` + `~/.local/bin/buildbeacon`, and push `main` + version tag to trigger GitHub Actions CI, GitHub Releases (`.zip` + SHA-256), and GitHub Pages.
- **Public Website Upgrades**: Upgraded `https://leizikang.github.io/BuildBeacon/` with per-project demo icons, live project search, Dock-only simulator mode, interactive Update Cadence chart, and synced Changelog.

## [0.2.0] — 2026-12-10

### Added
- **Custom macOS App Icon**: Added cel-shaded Xcode blueprint & forge-hammer cloud beacon `AppIcon.appiconset` (16px–1024px) plus matching web favicon and README icon.
- **Main Window & Dock-Only Display Modes**: Added `AppDisplayMode` (`Dock & Menu Bar`, `Dock Only`, `Menu Bar Only`), dynamic `MenuBarExtra(isInserted:)`, live Dock tile active-build badge, Dock click reopen, and background keep-alive when closing the Main Window.

## [0.1.0] — 2026-12-10

### Added
- Initial open-source release: macOS 15+ SwiftUI Menu Bar monitor & Wallboard, local CryptoKit ES256 App Store Connect client, zero-config `gh` CLI fallback, native completion notifications, and agent-native `buildbeacon` CLI + Agent Hooks.
