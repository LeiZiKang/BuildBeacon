---
name: buildbeacon
description: Query live Xcode Cloud and GitHub Actions build status, inspect exact failure reasons/compiler errors/failed jobs without opening a browser, wait reactively for a build to succeed or fail (exit 0/1 + JSON with diagnostics), or register completion watches via the local BuildBeacon CLI (~/.local/bin/buildbeacon) and ~/.buildbeacon/. Use whenever checking whether an Xcode Cloud / TestFlight or GitHub Actions CI/CD workflow passed or failed after pushing code, diagnosing why a cloud build failed, or monitoring active builds across projects.
---

# BuildBeacon · Agent Xcode Cloud Build Monitor

Use the locally installed `buildbeacon` CLI (`~/.local/bin/buildbeacon`) to inspect live Xcode Cloud build status or wait reactively for a build to finish — with zero polling loops and zero GitHub/App Store Connect API rate-limit overhead (reads the non-secret snapshot continuously synced by `BuildBeacon.app` at `~/.buildbeacon/state.json`).

## Prerequisites

- `BuildBeacon.app` should be running in the background to keep `~/.buildbeacon/state.json` fresh.
- Check `updatedAt` in `status` output; if stale or missing, launch `open -g /Applications/BuildBeacon.app`.

## Core Commands

### 1. Check current build status (instant, read-only)

```bash
# Human-readable summary of all tracked projects
buildbeacon status

# Structured JSON for programmatic parsing (builds[], state, branch, commitSHA, webURL)
buildbeacon status --json

# Only currently running or queued builds
buildbeacon status --active --json
```

`state` values: `running`, `queued`, `succeeded`, `failed`, `canceled`. Failed runs also display a compact single-line `failureSummary` when diagnostics are cached.

### 2. Inspect exact build failure reasons (no browser, low token cost)

When an Xcode Cloud or GitHub Actions build fails, `BuildBeacon.app` automatically fetches the failed actions/jobs, compiler/step errors, failed tests, or failed log excerpts via its local read-only ASC key or `gh` CLI and caches them as non-secret JSON in `~/.buildbeacon/diagnostics/`.

```bash
# Compact plain-text diagnostics for the latest failed build
buildbeacon errors

# Target a specific project, branch, commit, or run ID
buildbeacon errors --project "<ProjectName>" --commit "<short-sha>"
buildbeacon errors --run "<run-id>"

# Structured JSON for programmatic parsing (actions[], issues[], testFailures[], rawSummary)
buildbeacon errors --project "<ProjectName>" --json
```

Alias: `buildbeacon logs` works identically to `buildbeacon errors`.

### 3. Wait reactively for a build to finish (zero-token background wakeup)

After pushing a commit or merging a PR that triggers Xcode Cloud / TestFlight, run `wait` as a background command so the agent wakes up automatically the moment the build finishes:

```bash
buildbeacon wait \
  --project "<ProjectName>" \
  --branch main \
  --commit "$(git rev-parse --short HEAD)" \
  --agent "Coding Agent" \
  --timeout 1800
```

- Prints the completed build JSON (`state`, `workflowName`, `buildNumber`, `webURL`, duration, and `diagnostics` with exact errors/test failures whenever `state == "failed"`).
- **Exit code**:
  - `0` → build **succeeded**
  - `1` → build **failed** or **canceled**

### 4. Manage targeted completion watches

```bash
# Register a completion watcher (optional webhook or shell hook)
buildbeacon watch add \
  --agent "Release Agent" \
  --project "<ProjectName>" \
  --branch main \
  --commit "<short-sha>"

# Inspect or clean up watchers
buildbeacon watch list --json
buildbeacon watch remove <id>
buildbeacon watch clear
```

### 5. Local non-secret event bus

- `~/.buildbeacon/state.json` — latest polled build snapshot (`updatedAt`, `builds[]`, `failureSummary`).
- `~/.buildbeacon/events.jsonl` — append-only completion event log (includes `diagnostics` on failed builds).
- `~/.buildbeacon/diagnostics/<run-id>.json` — cached failure actions, compiler errors, and test failures.
- `~/.buildbeacon/watches.json` — active agent watch rules.
