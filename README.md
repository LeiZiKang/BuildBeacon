<p align="left">
  <img src="docs/assets/app-icon.png" width="76" height="76" alt="BuildBeacon App Icon" />
</p>

# BuildBeacon

[English](README.md) | [简体中文](README.zh-CN.md) · [Website](https://leizikang.github.io/BuildBeacon/) · [Usage Guide](https://leizikang.github.io/BuildBeacon/guide.html) · [Changelog](CHANGELOG.md)

**Monitor Xcode Cloud and opt-in GitHub Actions together on macOS. Free & source-available (MITNC-1.1).**

> **Interactive Web Preview:** https://leizikang.github.io/BuildBeacon/ · **Step-by-Step Guide:** https://leizikang.github.io/BuildBeacon/guide.html

<p align="center">
  <img src="./assets/preview-wallboard.png" width="680" alt="BuildBeacon Editorial Main Window" />
</p>

---

## Why BuildBeacon?

See which projects are running, open a failed build, and copy its diagnostics without switching between App Store Connect and GitHub.

- **Live Animated Dock Icon & Dock-Only Mode**: Runs in **Dock Only** mode by default so your menu bar stays clean. The Dock icon animates a spinning progress ring with your active build count, then settles to a crisp emerald `✓` or coral `✕` (0 timer overhead when idle). Switch to **Dock & Menu Bar** or **Menu Bar Only** anytime in Settings.
- **Single-Column Editorial Main Window & Always-on-Top Pin**: Inspired by Linear and Things 3 — monochrome segmented filters, accurate `running · queued` status header, 2px left status accents, real per-project App Icons, instant `⌘F` search, and a toolbar **Pin** toggle (`⇧⌘P`) to keep the window floating above other apps.
- **Filter by Project** in the main window or choose **Projects** in the menu bar. Select multiple projects, distinguish matching names by provider, and combine the selection with search and status. Tab counts include every matching run in the snapshot. Filters last for the current session and leave monitoring, notifications and the CLI unchanged.
- **Build Detail View** opens when you click a build row in the main window or project history. Follow live jobs and steps, review compiler errors, choose **Copy for Agent** on failures, or use **Open** to view the run in a browser.
- **Xcode Cloud** uses an App Store Connect `.p8` key. In **Settings › ASC API**, choose **Test Connection**, then **Save to Keychain**. Click the optional monthly compute budget strip to see daily estimates and calibrate them against App Store Connect usage.
- **GitHub Actions** is opt-in. In **Settings › GitHub**, enable monitoring, then add an `owner/repo` or use **Scan Repos**. The separate Xcode Cloud fallback finds recent repositories with `gh repo list` and reads GitHub Checks. Both use your local `gh` login.
- **Sparkle 2 Auto-Updates & Launch at Login**: Built-in Ed25519-signed Sparkle 2 updates via GitHub Pages `appcast.xml` and native `SMAppService` Launch at Login.
- **CLI and agent skill** let you wait for either provider with `buildbeacon wait` and inspect failures with `buildbeacon errors`.
- **100% Local & Auditable**: ES256 JWTs are signed locally via Apple CryptoKit from macOS Keychain. No telemetry, no relay servers.

<table>
  <tr>
    <td align="center" width="54%">
      <img src="./assets/preview-history.png" alt="Project Run History" />
      <br /><sub><b>Project Run History</b> · Success rate, 14-run health strip &amp; workflow filters</sub>
    </td>
    <td align="center" width="46%">
      <img src="./assets/preview-popover.png" alt="Menu Bar Popover" />
      <br /><sub><b>Menu Bar Popover</b> · Drag the bottom edge to resize it</sub>
    </td>
  </tr>
</table>

---

## Architecture

```mermaid
flowchart LR
    ASC["App Store Connect API<br/>(Keychain .p8 · ES256)"] --> Core["BuildBeaconCore<br/>(Poller · Search · EventBus)"]
    GH["Local gh CLI<br/>Opt-in GitHub Actions · Xcode Cloud Checks fallback"] --> Core
    Icons["Local Apps / DerivedData<br/>/ ASC Icon Token"] --> UI["BuildBeacon.app (macOS 15+)<br/>Editorial Window · Live Dock Icon · Optional Menu Bar"]
    Core --> UI
    Core --> Bus["~/.buildbeacon/<br/>state.json · events.jsonl · diagnostics/ · watches.json"]
    Bus --> CLI["buildbeacon<br/>status · errors · wait · watch"]
```

---

## Quick Start

See the **[Usage Guide](https://leizikang.github.io/BuildBeacon/guide.html)** for App Store Connect and GitHub setup, shortcuts, and troubleshooting.

### Requirements
- macOS 15.0+ (Universal Apple Silicon `arm64` & Intel `x86_64`)
- Xcode 16+ (only if building from source)

### Download or Build Locally
Download the latest Developer ID–signed and Apple-notarized macOS archive from **[GitHub Releases](https://github.com/LeiZiKang/BuildBeacon/releases/latest)**, unzip, and drag `BuildBeacon.app` to `/Applications`.

In v0.6.5, `./scripts/ship.sh --local-only` builds and installs the Release app at `/Applications/BuildBeacon.app` and the CLI at `~/.local/bin/buildbeacon`. On v0.6.4, add `--release-app` for a Release app build.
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
- **`.github/workflows/ci.yml`**: Runs core tests, CLI checks, and a macOS build on code changes in pull requests and pushes to `main`.
- **`.github/workflows/release.yml`**: On a version tag (`v*`), reuse uploaded release archives or build the app and CLI. Verify the archive and publish the Sparkle update feed in `docs/appcast.xml`.
- **`.github/workflows/pages.yml`**: Auto-deploys `docs/` to `https://leizikang.github.io/BuildBeacon/`.
- For a release, `./scripts/ship.sh <version>` updates the version, tests, installs locally, refreshes the charts, and pushes `main` and the tag. Use `./scripts/ship.sh --local-only` for local installation without publishing.

---

## Wake Up Coding Agents When Their Build Finishes

BuildBeacon.app is the single poller (holding your `.p8` key inside macOS Keychain and reusing your local `gh` CLI for opt-in GitHub Actions repositories). It mirrors non-secret snapshots to `~/.buildbeacon/state.json`, caches structured failure diagnostics (Xcode Cloud compiler errors & failed tests, plus GitHub Actions failed jobs/steps & log errors) to `~/.buildbeacon/diagnostics/`, and appends completion events to `~/.buildbeacon/events.jsonl`.

```bash
# Wait for the current commit and print the completion event as JSON
buildbeacon wait --project "Kestrel Notes" --commit "$(git rev-parse --short HEAD)" --agent "Auth Fix Agent"

# Inspect why a build failed directly from the terminal — no browser or ASC webpage needed
buildbeacon errors --project "Kestrel Notes"
buildbeacon errors --project "Kestrel Notes" --json

# Or register a one-shot webhook callback
buildbeacon watch add --agent "Release Agent" --project "Kestrel Notes" --commit a91f4c2 --webhook "http://127.0.0.1:8787/build-done"
```

### Bundled Agent Skill (`skills/buildbeacon/SKILL.md`)

The [bundled skill](skills/buildbeacon/SKILL.md) shows coding agents how to check both Xcode Cloud and GitHub Actions with `buildbeacon status --json`, inspect failures with `buildbeacon errors`, and wait for a build after a push.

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
- Sparkle 2 checks the **Ed25519 signature of the update archive** against the signature in `appcast.xml` before installation.

### Known Limits
- **Local source builds & Keychain prompts**: Official signed Releases preserve macOS Keychain trust smoothly across Sparkle updates; if you rebuild locally unsigned/ad-hoc via `./scripts/ship.sh --local-only`, macOS may prompt once to trust the rebuilt binary.
- BuildBeacon **runs outside App Sandbox** to invoke `gh`, resolve local icons, and write `~/.buildbeacon/`. Actions monitoring covers only selected repositories accessible to your authenticated `gh` account. BuildBeacon stores no GitHub tokens.

---

## Changelog & Update Cadence

See [CHANGELOG.md](CHANGELOG.md) for detailed release notes.

![BuildBeacon Update Cadence](./assets/changelog-activity.svg)

---

## License

MIT + No Capture License (`MITNC-1.1`) — see [LICENSE](LICENSE).

*BuildBeacon is an independent, source-available project with no affiliation to Apple Inc.*
