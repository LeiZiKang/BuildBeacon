# Changelog

All notable changes to BuildBeacon are documented in this file.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [0.6.4] — 2026-12-15

### Added
- Select one or more projects in the main window or menu bar. Search and status filters follow the same selection in both views. Use Active Only to select projects with builds in progress.
- Identify Xcode Cloud and GitHub Actions projects by their source badges, even when they share a name.
- Drag the bottom edge of the menu bar popover to resize it. BuildBeacon remembers the height. Double-click the edge to reset it.

### Fixed
- Ignore late App Store Connect responses after key rotation so an old authorization error cannot mark a healthy project as expired.
- Count matching runs consistently, clear removed projects from filters, and update open build details when a run finishes.
- Keep cached builds visible for projects that fail to refresh, flag stale data, and preserve compute estimates across snapshot updates.
- Preserve the existing GitHub CLI login when refreshing Actions and Checks, including when BuildBeacon starts from Finder.
- Clean up temporary CLI watches on completion and timeout, preserve concurrent watch updates, and reject invalid options and diagnostic requests for successful builds.

### Changed
- Build and release directly from the native Xcode 26 project, with version checks across Debug and Release configurations.

## [0.6.3] — 2026-12-12

### Fixed
- **GitHub Actions 64 KB Pipe Deadlock & Subprocess Timeout**: Fixed `GitHubChecksProvider.runProcess` draining `stdout`/`stderr` only after process exit, which deadlocked whenever `gh run view --log-failed` or `gh api` emitted more than macOS's 64 KB pipe buffer and left the wallboard stuck in `Updating...` without showing selected GitHub Actions repositories. Now drains `stdout` and `stderr` concurrently on launch, detaches `stdin`, enforces a 30-second timeout, and coalesces rapid repository toggle refreshes in Settings › GitHub.

## [0.6.2] — 2026-12-12

### Fixed
- **Immediate Upgrade Migration for Cached Compute Budget**: When upgrading from `v0.6.0` (whose cached `state.json` held uncalibrated 100% wall-clock totals with no daily breakdown), `BuildMonitorStore` now immediately recomputes the calibrated 28% estimate and populates the daily bar chart from `~/.buildbeacon/usage-cache.json` on launch instead of waiting for the 15-minute refresh interval.

## [0.6.1] — 2026-12-12

### Added
- **Visual Xcode Cloud Compute Budget Chart & 1-Click Calibration**: Clicking the bottom `Xcode Cloud` budget strip now opens a visual popover (`ComputeBudgetPopoverContent`) featuring a **Daily Est. Compute (Current Cycle)** bar chart, a multi-color **Project Share** stacked bar with ranked per-project totals, and an inline **Calibrate** flow (accepting `5h 22m`, `5.4`, `5:22`, or `322m`) that anchors the current cycle and learns your team's real compute-to-wall-clock ratio.

### Changed
- **Privacy-Safe ASC API Keychain Card**: Replaced the permanently visible plaintext `.p8` PEM text box in **Settings › ASC API** with a compact **Connected to App Store Connect · Keychain** card showing only Key ID, masked Issuer ID, and `Test Connection` / `Replace Key…` / `Remove` actions. The `.p8` file picker and collapsible PEM paste area only appear when adding or replacing a key.
- **Calibrated Default Compute Factor (`28%`)**: Applies a realistic default `0.28` compute-to-wall-clock ratio so estimated Xcode Cloud monthly compute hours closely match Apple's billed compute minutes instead of raw VM wall time (which includes unbilled VM boot, checkout, export, and upload wait).

### Fixed
- **App Store Connect Usage Link**: Updated the **ASC Usage ↗** shortcut to open the working `https://appstoreconnect.apple.com/access/ci/usage` route directly.

## [0.6.0] — 2026-12-12

### Added
- **Build Failure Diagnostics & `buildbeacon errors` CLI**: Automatically fetches Xcode Cloud failed actions, compiler/build errors (`file:line` + message), and failed test results via the official App Store Connect API (plus GitHub Checks `output` and GitHub Actions failed jobs/steps & cleaned `--log-failed` excerpts), caching them as non-secret JSON under `~/.buildbeacon/diagnostics/`. Adds `buildbeacon errors` (alias `logs`) for compact terminal & `--json` inspection, embeds `diagnostics` directly in `buildbeacon wait` failure payloads, adds one-line `↳` failure previews to `buildbeacon status`, and renders an inline `FailureDiagnosticsPanel` with **Copy for Agent** in Project History.
- **Opt-In GitHub Actions CI/CD Monitoring**: Monitor selected GitHub Actions repositories (e.g., GitHub Pages frontend websites, direct-release workflows, CLI tools) alongside Xcode Cloud in the same unified wallboard via your local authenticated `gh` CLI (1 API call per selected repo per poll, zero tokens stored). Includes a **Settings › GitHub** repository picker (manual `owner/repo` input + searchable local `gh` repo scanner), restrained `Actions` source badges, drill-down run history, and full CLI (`status`, `wait`, `errors`) support.
- **Interactive Build Detail View (All States)**: Clicking any build row — **running**, **queued**, **failed**, **succeeded**, or **canceled** — in the Main Window or Project History opens `BuildDetailView`, showing commit metadata with 1-click SHA copy, live per-action Xcode Cloud progress/warnings/errors, and GitHub Actions jobs with nested step-by-step live progress (auto-refreshing every 10s while active).
- **Estimated Monthly Xcode Cloud Compute Budget Strip**: Adds a slim bottom footer bar in the Main Window and Menu Bar Popover estimating monthly compute-hour consumption from official ASC per-action durations (cached once per completed run in `~/.buildbeacon/usage-cache.json`), with configurable Monthly Plan (`25h Free`–`10,000h`) and Reset Day (`1–31`) in **Settings › ASC API**, clickable per-project breakdown popover, and direct App Store Connect Usage shortcut.
- **Dynamic GitHub Octocat Menu Bar Glyph & Web Favicons**: Automatically switches the left-hand menu bar glyph to a crisp vector GitHub Octocat mark when only GitHub Actions builds are active or failing (keeping the cloud when idle or Xcode Cloud is active). Automatically resolves local frontend favicons (`public/`, `docs/`, `app/`, `static/`, `assets/`) and remote GitHub Pages favicons for web repositories, plus adds a 1-click custom emoji icon picker in **Settings › GitHub**.

## [0.5.12] — 2026-12-11

### Changed
- **Cloud-Left Menu Bar Icon with Organic Active Count Circle**: Redesigned the native macOS menu bar icon (`MenuBarIconRenderer` + `MenuBarIconAnimator`) so idle, all-clear, failed, and stale states show a clean colored cloud (`☁️`: blue idle, green all-clear, amber failed/stale), while active running builds smoothly bud a live count circle out to the right of the cloud with a subtle liquid metaball bridge, spring easing, and rotating progress arc (with zero background timer overhead when idle).

## [0.5.11] — 2026-12-11

### Added
- **Traffic-Light Colored Menu Bar Icon**: Replaced the monochrome cloud template icon with a crisp `@2x` colored traffic-light ring (`MenuBarIconRenderer`) mirroring the live Dock icon — **Blue** when idle or running active builds (with active count centered inside the ring), **Green** (`✓`) when all Xcode Cloud projects are healthy, and **Yellow / Amber** when builds fail (with failed count centered) or ASC auth is stale (`!`), legible on both Light and Dark macOS menu bars.
- **Reusable `MacPresentationKit` (`0.1.0`) + `presentation-defaults.json`**: Extracted the three-mode macOS Dock/Menu Bar presentation engine into a standalone MIT Swift Package (`https://github.com/LeiZiKang/MacPresentationKit`) and embedded it in BuildBeacon via a bundled `Apps/macOS/Resources/presentation-defaults.json`.

## [0.5.10] — 2026-12-11

### Fixed
- **Menu Bar Only Visibility & Cold Launch (`NSStatusItem` App Lifecycle)**: Moved `StatusBarController` and `AppPresentationCoordinator` synchronization into `AppPresentationDelegate` (driven by `applicationDidFinishLaunching` and `BuildMonitorStore.onPresentationInvalidated`), so switching to **Menu Bar Only** with the Main Window closed—or cold-launching in **Menu Bar Only** mode—always shows the top-right status bar icon and opens Main Window / Settings reliably. Assigned a dedicated `NSStatusItem` `autosaveName` (`io.github.leizikang.buildbeacon.statusitem`) and explicit `isVisible = true` to avoid stale macOS 26/27 `NSStatusItem VisibleCC Item-0 = 0` entries hiding the status icon.

## [0.5.9] — 2026-12-11

### Added
- **Per-App Last-Checked Timestamps & Explicit Stale / Auth-Expired State**: Every project section, project history view, and menu bar popover now displays its own `Checked <age>` timestamp. When App Store Connect auth expires (`HTTP 401/403`) or polling fails, cached builds switch to an explicit amber **Stale / Auth expired** state (dimmed cached rows, amber Dock `!` icon, `exclamationmark.icloud` menu bar icon, 1-click **Update Key** banner, and `[STALE:...]` CLI markers) while preserving each project's true last-checked time instead of leaving old green checks looking live.

## [0.5.8] — 2026-12-11

### Fixed
- **App Store Connect Partial-404 Resilience**: `ASCClient.fetchAllBuildRuns` now skips individual orphaned or deleted `ciProducts` entries that return `HTTP 404` on `/buildRuns` instead of canceling the task group and hiding builds from every healthy Xcode Cloud project.

## [0.5.7] — 2026-12-11

### Fixed
- **Native AppKit Menu Bar (`NSStatusItem` + `NSPopover`)**: Replaced SwiftUI `MenuBarExtra(isInserted:)` with `StatusBarController` and dispatched AppKit presentation updates asynchronously off SwiftUI view transactions, fixing a macOS 27 `AppKitWindowController.updateRootHost` ↔ `AppGraph.graphDidChange` stack-overflow crash when launching macOS 15 SDK-linked CI builds in the foreground.

## [0.5.6] — 2026-12-11

### Fixed
- **SwiftUI `AppGraph` Launch Recursion on macOS 27**: Extracted menu commands into `BuildBeaconCommands`, captured initial launch behavior once, moved `store.summary` observation inside `MenuBarStatusLabel.body`, and tracked `MenuBarExtra` insertion with local `@State` so `BuildBeaconApp.body` never invalidates the root `AppGraph` scene hierarchy during polling.

## [0.5.5] — 2026-12-11

### Fixed
- **Release Launch Crash (`UNUserNotificationCenter` Swift 6 Isolation)**: Switched `NotificationManager.configure()` and `post(events:)` from ObjC completion handlers to `async/await` inside `Task`, eliminating a Swift 6 `@MainActor` isolation trap (`SIGTRAP`) that crashed Release builds when `UNUserNotificationCenter` invoked its callback on a background XPC queue.

## [0.5.4] — 2026-12-11

### Added
- **Pin Window on Top (`⇧⌘P`)**: Added a quiet toolbar Pin button (`pin` / `pin.fill`, with subtle cool-blue active state) in both the Main Window and Project Run History views — plus a **Window › Pin Window on Top** menu toggle — to keep BuildBeacon floating above other windows (`NSWindow.Level.floating`), persisted across launches.
- **Automatic GitHub Pages Appcast Deployment**: Added a `workflow_run` trigger on `.github/workflows/pages.yml` so GitHub Pages automatically republishes `docs/appcast.xml` after every release build completes.

## [0.5.3] — 2026-12-11

### Added
- **Developer ID Signing, Apple Notarization & Universal Binaries**: Official GitHub Releases now ship as Universal macOS 15+ binaries (`arm64` Apple Silicon + `x86_64` Intel) for both `BuildBeacon.app` and the `buildbeacon` CLI, with Hardened Runtime, inside-out Sparkle 2 Developer ID signing, Apple Notarization & stapling, and clean Gatekeeper verification.
- **SEO, GSO & Social Preview Cards**: Added a 1200×630 `docs/assets/og-card.png` social card, Open Graph & X/Twitter meta tags, JSON-LD structured data (`SoftwareApplication` & `FAQPage`), `docs/robots.txt`, `docs/sitemap.xml`, `docs/llms.txt`, and explicit Security & Known Limits sections in both READMEs.

## [0.5.2] — 2026-12-10

### Changed & Polished
- **Editorial UI Micro-Details**: Replaced high-saturation system-blue segmented pickers across `WallboardView`, `ProjectDetailView`, and `MenuBarPopoverView` with a restrained monochrome `EditorialSegmentedControl`; refined top-bar status precision (`2 running · 1 queued`), concentric queued marks, 2px left status accents, softer cool-indigo coding-agent badges, hoverable project headers, and aligned 40pt dividers.
- **Unified Obsidian Beacon App Icon**: Replaced the legacy static `AppIcon.appiconset`, website hero icon, and favicon with the minimalist obsidian squircle + smooth blue-to-cyan gradient beacon ring + white cloud glyph matching the live Dock icon.
- **GitHub Pages Redesign & Dedicated Usage Guide**: Rebuilt `docs/index.html` with an interactive Editorial Main Window, clickable Project Run History drill-down, and live Dock icon preview, plus added a bilingual Usage Guide page (`docs/guide.html`) and synced bilingual READMEs with real UI screenshots.

### Fixed
- **GitHub Pages Deploy CI**: Split `.github/workflows/pages.yml` into separate `build` and `deploy` jobs to fix the artifact-indexing race condition that failed Pages deployments on `v0.5.0` and `v0.5.1`.

## [0.5.1] — 2026-12-10

### Added
- **Discovered ASC Projects List**: **Settings → ASC API** now displays a live **Discovered Projects** section listing every Xcode Cloud product accessible to your App Store Connect API key (with app icons, primary branch, recent run counts, live status marks, and a manual refresh button).

## [0.5.0] — 2026-12-10

### Added
- **Live Animated Dock Icon**: BuildBeacon's macOS Dock icon now dynamically renders a minimalist squircle showing a rotating blue/cyan progress ring with the centered active Xcode Cloud build count while builds are running, switching immediately to a green checkmark (`✓`) when all builds pass or a coral-red error mark (`✕`) when a build fails.
- **Inline Last-Updated Indicator**: Displays how long ago build status was synced (`Just now`, `42s ago`, `2m ago`) directly alongside the Refresh action.

### Changed
- **Editorial Single-Column UI Redesign**: Replaced the multi-column sidebar, hero KPI boxes, and bordered card grid with a restrained, Linear/Things-inspired single-column Editorial layout with clean project grouping, 1px hairline build rows, collapsible `⌘F` inline search, stripped redundant leading project prefixes from workflow names, and a matching `< All Projects` drill-in Run History view.
- **Display Mode Exclusively in Settings**: Removed the Display Mode picker from the Main Window toolbar, sidebar footer, and top `Builds` menu bar so Display Mode lives cleanly in **Settings → General**.

## [0.4.2] — 2026-12-10

### Added
- **Action Start Build Timestamp & Duration**: Every Xcode Cloud action row across Overview project cards, the Menu Bar popover, Project Run History, and health-strip tooltips now displays its exact 24-hour start build timestamp (e.g., `Dec 10, 2026, 19:35`) paired with its live or completed build duration.

## [0.4.1] — 2026-12-10

### Added
- **Launch at Login (`SMAppService`)**: Added dedicated `LaunchAtLoginController` with automatic System Settings synchronization, **Builds → Launch at Login** menu toggle, and **Settings → General** approval prompt / error reporting with a 1-click **Open Login Items…** button.

### Changed & Fixed
- **Default Display Mode**: Default new installs to **Dock Only** mode so BuildBeacon never crowds the macOS menu bar unless enabled.
- **Release CI Fix**: Fixed case-insensitive macOS glob duplication in `.github/workflows/release.yml` so Sparkle Ed25519-signed `docs/appcast.xml` publishes cleanly to GitHub Pages.

## [0.4.0] — 2026-12-10

### Added
- **Project Xcode Cloud Run History Drill-Down**: Click any project card (or select a project in the sidebar / menu bar popover) to inspect its chronological Xcode Cloud Run History — including success rate, average duration, 14-run health timeline strip, workflow & status filters, commit messages, and 1-click log links.
- **Native 2-Column macOS UI Overhaul**: Redesigned the Main Window as a clean macOS `NavigationSplitView` pairing a translucent collapsible project sidebar (`Overview`, `Active Builds`, `Needs Attention`, and all projects with real App Icons) with a refined summary ribbon and hover-elevated project cards.
- **Sparkle 2 Automatic Updates**: Embedded Sparkle 2 (`SPUStandardUpdaterController`) with 6-hour background checks, `Check for Updates…` menu item, **Settings → Updates** tab, and automated Ed25519-signed `docs/appcast.xml` publishing via `.github/workflows/release.yml` on GitHub Pages (`https://leizikang.github.io/BuildBeacon/appcast.xml`).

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
