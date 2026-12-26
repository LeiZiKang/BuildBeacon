---
name: buildbeacon
description: Check Xcode Cloud and opt-in GitHub Actions builds, inspect failure diagnostics, wait for matching builds, and manage completion watches with the local BuildBeacon CLI. Use after pushing code, when diagnosing a failed build, or when monitoring active workflows.
---

# BuildBeacon · Xcode Cloud and GitHub Actions

Use `~/.local/bin/buildbeacon` to read local snapshots and completion events from `BuildBeacon.app`. The CLI makes no additional provider API calls while waiting.

## Prerequisites

- `BuildBeacon.app` should be running in the background to keep `~/.buildbeacon/state.json` fresh.
- Check `updatedAt` in `status` output; if stale or missing, launch `open -g /Applications/BuildBeacon.app`.

## Project filters

In v0.6.5, `--project` accepts a project display name such as `"Kestrel Notes"` or the `owner/repo` of a monitored GitHub Actions repository such as `octocat/portfolio`. Use the display name on v0.6.4. Add `--commit` or `--branch` to narrow the match.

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

After a push or merge that triggers Xcode Cloud or GitHub Actions, run `wait` in the background. With `--commit`, the CLI keeps waiting while a matching workflow is still active in the snapshot.

```bash
buildbeacon wait \
  --project "<ProjectName>" \
  --branch main \
  --commit "$(git rev-parse --short HEAD)" \
  --agent "Coding Agent" \
  --timeout 1800
```

On completion, read `build.state` in the JSON event. A failed build can also include `diagnostics` when available.

| `buildbeacon wait` exit code | Meaning |
| --- | --- |
| `0` | The matching build succeeded. |
| `1` | The matching build failed or was canceled. If no event was printed, check stderr for a watch registration error. |
| `2` | Invalid CLI option or option value. |
| `124` | Timed out waiting for a matching build to finish. Check `buildbeacon status --json` before reporting the outcome. |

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
buildbeacon watch remove "<id>"
buildbeacon watch clear
```

### 5. Local non-secret event bus

- `~/.buildbeacon/state.json` — latest polled build snapshot (`updatedAt`, `builds[]`, `failureSummary`).
- `~/.buildbeacon/events.jsonl` — append-only completion event log (includes `diagnostics` on failed builds).
- `~/.buildbeacon/diagnostics/<run-id>.json` — cached failure actions, compiler errors, and test failures.
- `~/.buildbeacon/watches.json` — active agent watch rules.
