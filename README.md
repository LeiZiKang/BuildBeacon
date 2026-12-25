<p align="left">
  <img src="docs/assets/app-icon.png" width="76" height="76" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md) · [Website](https://leizikang.github.io/BuildBeacon/) · [Usage Guide](https://leizikang.github.io/BuildBeacon/guide.html) · [Changelog](CHANGELOG.md)

**A free, MITNC-1.1-licensed, 100% local macOS monitor for Xcode Cloud across every app in your team.**

> **Interactive Web Preview:** https://leizikang.github.io/BuildBeacon/ · **Step-by-Step Guide:** https://leizikang.github.io/BuildBeacon/guide.html

<p align="center">
  <img src="./assets/preview-wallboard.png" width="680" alt="BuildBeacon Editorial Main Window" />
</p>

---

## Why BuildBeacon?

When you maintain multiple iOS, watchOS, or macOS apps in parallel, tracking Xcode Cloud becomes frustrating:
- App Store Connect web requires switching apps one by one and expires sessions frequently.
- Xcode's Report Navigator only shows builds for the currently open workspace.

**BuildBeacon** solves this in one quiet, native SwiftUI macOS app:
- **Live Animated Dock Icon & Dock-Only Mode**: Runs in **Dock Only** mode by default so your menu bar stays clean. The Dock icon animates a spinning progress ring with your active build count, then settles to a crisp emerald `✓` or coral `✕` (0 timer overhead when idle). Switch to **Dock & Menu Bar** or **Menu Bar Only** anytime in Settings.
- **Single-Column Editorial Main Window & Always-on-Top Pin**: Inspired by Linear and Things 3 — monochrome segmented filters, accurate `running · queued` status header, 2px left status accents, real per-project App Icons, instant `⌘F` search, and a toolbar **Pin** toggle (`⇧⌘P`) to keep the window floating above other apps.
- **Filter by Project** in the main window or choose **Projects** in the menu bar. Select multiple projects, distinguish matching names by provider, and combine the selection with search and status. Tab counts include every matching run in the snapshot. Filters last for the current session and leave monitoring, notifications and the CLI unchanged.
- **Clickable Project Run History**: Click any project header to drill into its chronological Xcode Cloud Run History — success rate, average duration, 14-run health timeline, workflow/status filters, and 1-click browser log links.
- **One Read-Only ASC Key (with Auto-Discovery) or Zero-Config `gh` CLI**: Drop a read-only App Store Connect `.p8` key into **Settings › ASC API** to automatically list every discovered Xcode Cloud product in your team, or start zero-config with your local authenticated `gh` CLI.
- **Sparkle 2 Auto-Updates & Launch at Login**: Built-in Ed25519-signed Sparkle 2 updates via GitHub Pages `appcast.xml` and native `SMAppService` Launch at Login.
- **Agent-Native Build Wakeup (`buildbeacon` CLI + Skill)**: Wake up the exact coding agent owning a commit when its Xcode Cloud build settles — zero token polling and zero `.p8` key exposure.
- **100% Local & Auditable**: ES256 JWTs are signed locally via Apple CryptoKit from macOS Keychain. No telemetry, no relay servers.

<table>
  <tr>
    <td align="center" width="54%">
      <img src="./assets/preview-history.png" alt="Project Run History" />
      <br /><sub><b>Project Run History</b> · Success rate, 14-run health strip &amp; workflow filters</sub>
    </td>
    <td align="center" width="46%">
      <img src="./assets/preview-popover.png" alt="Menu Bar Popover" />
      <br /><sub><b>Optional Menu Bar Popover</b> · Unified Editorial styling</sub>
    </td>
  </tr>
</table>

---

## Architecture

```mermaid
flowchart LR
    ASC["App Store Connect API<br/>(Keychain .p8 · ES256)"] --> Core["BuildBeaconCore<br/>(Poller · Search · EventBus)"]
    GH["Local gh CLI<br/>(Zero-Config Check Runs)"] --> Core
    Icons["Local Apps / DerivedData<br/>/ ASC Icon Token"] --> UI["BuildBeacon.app (macOS 15+)<br/>Editorial Window · Live Dock Icon · Optional Menu Bar"]
    Core --> UI
    Core --> Bus["~/.buildbeacon/<br/>state.json · events.jsonl · watches.json"]
    Bus --> CLI["buildbeacon wait / watch<br/>(Zero-Token Agent Wakeup)"]
```

---

## Quick Start

See the full **[Usage Guide](https://leizikang.github.io/BuildBeacon/guide.html)** for step-by-step App Store Connect API setup, shortcuts, and FAQ.

### Requirements
- macOS 15.0+ (Universal Apple Silicon `arm64` & Intel `x86_64`)
- Xcode 16+ (only if building from source)

### Download or Build Locally
Download the latest Developer ID–signed and Apple-notarized macOS archive from **[GitHub Releases](https://github.com/LeiZiKang/BuildBeacon/releases/latest)**, unzip, and drag `BuildBeacon.app` to `/Applications`.

Or build & install locally from source in one step:
```bash
git clone https://github.com/LeiZiKang/BuildBeacon.git
cd BuildBeacon
./scripts/ship.sh --local-only
```
Or open `BuildBeacon.xcworkspace` in Xcode, select the **`BuildBeacon`** scheme, and press `⌘R`.

### Run Core Unit Tests
```bash
swift test --package-path Packages/BuildBeaconCore
```

---

## Unified Local + Public CI/CD

BuildBeacon ships with a synchronized local + public release pipeline:
- **`.github/workflows/ci.yml`**: Runs `swift test`, release CLI checks and a macOS build of the committed workspace on pull requests and pushes to `main`.
- **`.github/workflows/release.yml`**: Triggered on version tags (`v*`) to package and publish `BuildBeacon-vX.Y.Z-macOS.zip`, `buildbeacon-cli-vX.Y.Z-macOS.zip`, `SHA256SUMS.txt`, and Ed25519-signed Sparkle `docs/appcast.xml`.
- **`.github/workflows/pages.yml`**: Auto-deploys `docs/` to `https://leizikang.github.io/BuildBeacon/`.
- **`scripts/ship.sh`**: Updates local + public together in one command:
  ```bash
  ./scripts/ship.sh 0.5.2          # Bump version, test, rebuild local /Applications/BuildBeacon.app & CLI, refresh charts, push main + tag
  ./scripts/ship.sh --local-only   # Rebuild & reinstall local App + CLI only
  ```

---

## Wake Up Coding Agents When Their Build Finishes

BuildBeacon.app is the single poller (holding your `.p8` key inside macOS Keychain and reusing your local `gh` CLI for opt-in GitHub Actions repositories). It mirrors non-secret snapshots to `~/.buildbeacon/state.json`, caches structured failure diagnostics (Xcode Cloud compiler errors & failed tests, plus GitHub Actions failed jobs/steps & log errors) to `~/.buildbeacon/diagnostics/`, and appends completion events to `~/.buildbeacon/events.jsonl`.

```bash
# Block with 0 API calls & 0 LLM tokens until the build finishes (exit 0 = succeeded, 1 = failed + diagnostics JSON)
buildbeacon wait --project "Kestrel Notes" --commit "$(git rev-parse --short HEAD)" --agent "Auth Fix Agent"

# Inspect why a build failed directly from the terminal — no browser or ASC webpage needed
buildbeacon errors --project "Kestrel Notes"
buildbeacon errors --project "Kestrel Notes" --json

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

## Security & Known Limits

### Security
- **Developer ID signed & Apple notarized**: Official GitHub Releases (starting in `v0.5.3`) are signed with Apple Developer ID, hardened runtime enabled, and notarized + stapled via Apple's Notary service — no Gatekeeper workarounds required.
- **Keychain-only credentials**: Your App Store Connect `.p8` private key is stored exclusively in macOS Keychain and never written to `~/.buildbeacon/`.
- **Local JWT signing & direct traffic**: Short-lived ES256 JWTs are signed locally via Apple CryptoKit. All API calls go directly from your Mac to `api.appstoreconnect.apple.com` (or through your local `gh` CLI). Zero telemetry, zero analytics, zero relay servers.
- **Agent isolation**: Coding agents read only the non-secret snapshot (`~/.buildbeacon/state.json`) and event bus (`~/.buildbeacon/events.jsonl`), never your `.p8` key.
- **Signed update metadata**: Sparkle 2 updates on GitHub Pages (`appcast.xml`) are verified with an Ed25519 signature before installing.

### Known Limits
- **Local source builds & Keychain prompts**: Official signed Releases preserve macOS Keychain trust smoothly across Sparkle updates; if you rebuild locally unsigned/ad-hoc via `./scripts/ship.sh --local-only`, macOS may prompt once to trust the rebuilt binary.
- **Unsandboxed local access**: App Sandbox is intentionally disabled so BuildBeacon can inspect local workspace git remotes, invoke `gh`, resolve local app icons, and write `~/.buildbeacon/`.

---

## Changelog & Update Cadence

See [CHANGELOG.md](CHANGELOG.md) for detailed release notes.

![BuildBeacon Update Cadence](./assets/changelog-activity.svg)

---

## License

MIT + No Capture License (`MITNC-1.1`) — see [LICENSE](LICENSE).

*BuildBeacon is an independent open-source project and is not affiliated with Apple Inc.*
