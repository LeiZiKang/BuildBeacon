<p align="left">
  <img src="docs/assets/app-icon.png" width="84" height="84" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md)

**A native, 100% local macOS menu bar app and multi-project Wallboard for Xcode Cloud.**

See how many Xcode Cloud builds are currently running, queued, or failing across **every app in your Apple Developer team** — without clicking through App Store Connect one app at a time.

> **Interactive Web Demo:** https://leizikang.github.io/BuildBeacon/

---

## Why BuildBeacon?

When you maintain multiple iOS, watchOS, or macOS apps in parallel, tracking Xcode Cloud becomes frustrating:
- App Store Connect web requires switching apps one by one and expires sessions frequently.
- Xcode's Report Navigator only shows builds for the currently open workspace.

**BuildBeacon** solves this in one lightweight SwiftUI macOS app:
- **Main Window & Flexible Display Modes**: Run as a full Main Window app in **Dock Only** mode (keeping your macOS menu bar completely uncluttered, with a live active-build badge on the Dock icon), **Dock & Menu Bar**, or **Menu Bar Only** — switch anytime from the toolbar or **Settings → General**.
- **Menu Bar Active Badge**: Optional glanceable counter showing how many builds are currently running or queued across all projects.
- **Secondary-Monitor Wallboard**: Keep the responsive multi-column Main Window open on a side display, or close it while background polling stays active and reopen with a Dock click or `⌘1`.
- **One Read-Only Key Covers Everything**: Connects directly to Apple's official `/v1/ciProducts` and `/v1/ciProducts/{id}/buildRuns` APIs using a single read-only `.p8` key stored in your local macOS Keychain.
- **Zero-Config GitHub CLI Mode**: Works immediately with your local authenticated `gh` CLI (`gh auth status`) by scanning recent repositories for Xcode Cloud check-runs.
- **Native Completion Alerts**: Posts macOS notifications when any active build succeeds or fails — click to jump straight to the build log.
- **Agent-Native Build Wakeup (`buildbeacon` CLI + Hooks)**: Wake up the exact coding agent (Claude Code, Antigravity, Codex, etc.) that owns a commit when its Xcode Cloud build completes — with zero token polling and zero `.p8` key exposure.
- **Zero Dependencies, Zero Backend**: ES256 JWTs are signed locally via Apple CryptoKit. No telemetry, no relay servers.

---

## Wake Up Coding Agents When Their Build Finishes

BuildBeacon.app is the single poller (holding your `.p8` key inside macOS Keychain). It mirrors non-secret snapshots to `~/.buildbeacon/state.json` and appends completion events to `~/.buildbeacon/events.jsonl`.

### 1. Zero-Token Reactive Wait (`buildbeacon wait`)
Install the bundled CLI from `Packages/BuildBeaconCore`:
```bash
cd Packages/BuildBeaconCore
swift build -c release
cp .build/release/buildbeacon /usr/local/bin/buildbeacon
```
Right after any coding agent pushes a commit, run `buildbeacon wait` as a background task:
```bash
buildbeacon wait --project "Kestrel Notes" --commit "$(git rev-parse --short HEAD)" --agent "Auth Fix Agent"
```
- Uses 0 extra API calls and 0 LLM tokens while waiting;
- Shows a live `Auth Fix Agent` badge on that build inside BuildBeacon's menu bar and Wallboard;
- Prints the structured JSON completion payload and exits `0` (succeeded) or `1` (failed/canceled) the instant the build finishes, automatically waking up the owning agent.

### 2. Targeted Watches & Agent Hooks
Register a one-shot webhook or local shell callback for a specific commit:
```bash
buildbeacon watch add \
  --agent "Release Agent" \
  --project "Kestrel Notes" \
  --commit a91f4c2 \
  --webhook "http://127.0.0.1:8787/build-done"
```
Or configure global/per-project webhooks and opt-in shell hooks in **Settings → Agent Hooks**. Test your pipeline locally anytime without waiting for a real build:
```bash
buildbeacon simulate-complete --project "Kestrel Notes" --commit a91f4c2 --state succeeded
```

---

## Quick Start

### Requirements
- macOS 15.0+
- Xcode 16+

### Build & Run
```bash
git clone https://github.com/LeiZiKang/BuildBeacon.git
cd BuildBeacon
open BuildBeacon.xcworkspace
```
Select the **`BuildBeacon`** scheme and press `⌘R`.

### Run Core Unit Tests
```bash
cd Packages/BuildBeaconCore
swift test
```

---

## Connecting Your Builds

1. **App Store Connect API (Recommended — covers every app & manual trigger)**
   - Open [App Store Connect](https://appstoreconnect.apple.com) → **Users and Access** → **Integrations** → **App Store Connect API**.
   - Create a Team Key with **Developer** (read-only access is sufficient for Xcode Cloud monitoring).
   - Open BuildBeacon **Settings → App Store Connect**, enter your **Issuer ID**, **Key ID**, and choose your `.p8` file, then click **Test Connection** and **Save to Keychain**.

2. **GitHub CLI Mode (Zero-Config)**
   - Ensure `gh auth status` is signed in locally.
   - Keep **GitHub CLI Fallback** enabled in BuildBeacon **Settings → GitHub CLI**.

---

## Repository Layout

```text
BuildBeacon/
├── BuildBeacon.xcworkspace      # Open in Xcode (app + local core package)
├── Packages/BuildBeaconCore/    # Pure Swift core: models, CryptoKit ES256 JWT, ASC client, gh provider, Keychain, polling store & tests
├── Apps/macOS/                  # SwiftUI MenuBarExtra, Wallboard, Settings, Notifications (XcodeGen project.yml)
├── docs/                        # GitHub Pages landing page & interactive browser simulator
└── .github/workflows/           # CI tests & automatic GitHub Pages deployment
```

---

## License

MIT License — see [LICENSE](LICENSE).

*BuildBeacon is an independent open-source project and is not affiliated with Apple Inc.*
