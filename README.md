<p align="left">
  <img src="docs/assets/app-icon.png" width="84" height="84" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md) · [Website](https://leizikang.github.io/BuildBeacon/) · [Changelog](CHANGELOG.md)

**A native, 100% local macOS Main Window & Menu Bar monitor for Xcode Cloud across every app in your team.**

> **Interactive Web Demo & Docs:** https://leizikang.github.io/BuildBeacon/

---

## Why BuildBeacon?

When you maintain multiple iOS, watchOS, or macOS apps in parallel, tracking Xcode Cloud becomes frustrating:
- App Store Connect web requires switching apps one by one and expires sessions frequently.
- Xcode's Report Navigator only shows builds for the currently open workspace.

**BuildBeacon** solves this in one lightweight SwiftUI macOS app:
- **Main Window & Dock-Only Mode**: Native 2-column `NavigationSplitView` Main Window with **Dock Only** mode (keeping your macOS menu bar completely uncluttered, with a live active-build badge on the Dock icon), **Dock & Menu Bar**, or **Menu Bar Only**.
- **Clickable Project Run History**: Click any project card (or select a project in the sidebar) to inspect its chronological Xcode Cloud Run History — with success rate, average duration, 14-run health timeline strip, workflow/state filters, and 1-click log links.
- **Per-Project App Icons & Instant Search (`⌘F`)**: Every project card automatically resolves its real macOS/iOS App Icon and filters instantly by project name, workflow, branch, commit SHA, or watching agent.
- **Sparkle 2 Auto-Updates**: Built-in Sparkle 2 updater checking `https://leizikang.github.io/BuildBeacon/appcast.xml` every 6 hours with Ed25519 signature verification (`Settings → Updates` & `Check for Updates…`).
- **One Read-Only Key or Zero-Config `gh` CLI**: Connects directly to Apple's `/v1/ciProducts` and `/buildRuns` APIs via a local Keychain `.p8` key, or discovers Xcode Cloud check-runs automatically through your local authenticated `gh` CLI.
- **Agent-Native Build Wakeup (`buildbeacon` CLI + Hooks)**: Wake up the exact coding agent owning a commit when its Xcode Cloud build completes — with zero token polling and zero `.p8` key exposure.
- **Zero Dependencies, Zero Backend**: ES256 JWTs are signed locally via Apple CryptoKit. No telemetry, no relay servers.

---

## Architecture

```mermaid
flowchart LR
    ASC["App Store Connect API<br/>(Keychain .p8 · ES256)"] --> Core["BuildBeaconCore<br/>(Poller · Search · EventBus)"]
    GH["Local gh CLI<br/>(Zero-Config Check Runs)"] --> Core
    Icons["Local Apps / DerivedData<br/>/ ASC Icon Token"] --> UI["BuildBeacon.app (macOS 15+)<br/>Main Window · Dock Badge · Optional Menu Bar"]
    Core --> UI
    Core --> Bus["~/.buildbeacon/<br/>state.json · events.jsonl · watches.json"]
    Bus --> CLI["buildbeacon wait / watch<br/>(Zero-Token Agent Wakeup)"]
```

---

## Quick Start

### Requirements
- macOS 15.0+
- Xcode 16+ (if building from source)

### Download or Build Locally
Download the latest prebuilt macOS archive from **[GitHub Releases](https://github.com/LeiZiKang/BuildBeacon/releases/latest)**, or build & install locally in one step:
```bash
git clone https://github.com/LeiZiKang/BuildBeacon.git
cd BuildBeacon
./scripts/ship.sh --local-only
```
Or open `BuildBeacon.xcworkspace` in Xcode, select the **`BuildBeacon`** scheme, and press `⌘R`.

### Run Core Unit Tests
```bash
cd Packages/BuildBeaconCore
swift test
```

---

## Unified Local + Public CI/CD

BuildBeacon ships with a synchronized local + public release pipeline:
- **`.github/workflows/ci.yml`**: Runs `swift test`, release CLI build, XcodeGen, and macOS app build verification on every push & PR.
- **`.github/workflows/release.yml`**: Triggered on version tags (`v*`) to package and publish `BuildBeacon-vX.Y.Z-macOS.zip` + `SHA256SUMS.txt` on GitHub Releases.
- **`.github/workflows/pages.yml`**: Auto-deploys `docs/` to `https://leizikang.github.io/BuildBeacon/`.
- **`scripts/ship.sh`**: Updates local + public together in one command:
  ```bash
  ./scripts/ship.sh 0.3.0          # Bump version, test, rebuild local /Applications/BuildBeacon.app & CLI, refresh charts, push main + tag v0.3.0
  ./scripts/ship.sh --local-only   # Rebuild & reinstall local App + CLI only
  ```

---

## Wake Up Coding Agents When Their Build Finishes

BuildBeacon.app is the single poller (holding your `.p8` key inside macOS Keychain). It mirrors non-secret snapshots to `~/.buildbeacon/state.json` and appends completion events to `~/.buildbeacon/events.jsonl`.

```bash
# Block with 0 API calls & 0 LLM tokens until the build finishes (exit 0 = succeeded, 1 = failed)
buildbeacon wait --project "Kestrel Notes" --commit "$(git rev-parse --short HEAD)" --agent "Auth Fix Agent"

# Or register a one-shot webhook callback
buildbeacon watch add --agent "Release Agent" --project "Kestrel Notes" --commit a91f4c2 --webhook "http://127.0.0.1:8787/build-done"
```

### Bundled Agent Skill (`skills/buildbeacon/SKILL.md`)

BuildBeacon ships a ready-to-use Agent Skill at [`skills/buildbeacon/SKILL.md`](skills/buildbeacon/SKILL.md) so coding agents (**Claude Code**, **Codex**, **Antigravity / Gemini**, etc.) automatically know how to check Xcode Cloud build status (`buildbeacon status --json`) and wait reactively (`buildbeacon wait`) after pushing code:

```bash
# Install via npx skills (recommended)
npx skills add LeiZiKang/BuildBeacon --skill buildbeacon

# Or symlink directly from a local clone
ln -sfn "$(pwd)/skills/buildbeacon" ~/.claude/skills/buildbeacon
ln -sfn "$(pwd)/skills/buildbeacon" ~/.codex/skills/buildbeacon
```

---

## Changelog & Update Cadence

See [CHANGELOG.md](CHANGELOG.md) for detailed release notes.

![BuildBeacon Update Cadence](./assets/changelog-activity.svg)

---

## License

MIT License — see [LICENSE](LICENSE).

*BuildBeacon is an independent open-source project and is not affiliated with Apple Inc.*
