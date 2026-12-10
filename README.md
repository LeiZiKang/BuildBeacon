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

**BuildBeacon** solves this in one lightweight SwiftUI menu bar utility:
- **Menu Bar Active Badge**: Always shows how many builds are currently running or queued across all projects.
- **Secondary-Monitor Wallboard**: Pop out a responsive multi-column dashboard window onto a side display.
- **One Read-Only Key Covers Everything**: Connects directly to Apple's official `/v1/ciProducts` and `/v1/ciProducts/{id}/buildRuns` APIs using a single read-only `.p8` key stored in your local macOS Keychain.
- **Zero-Config GitHub CLI Mode**: Works immediately with your local authenticated `gh` CLI (`gh auth status`) by scanning recent repositories for Xcode Cloud check-runs.
- **Native Completion Alerts**: Posts macOS notifications when any active build succeeds or fails — click to jump straight to the build log.
- **Zero Dependencies, Zero Backend**: ES256 JWTs are signed locally via Apple CryptoKit. No telemetry, no relay servers.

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
