#!/usr/bin/env bash
set -euo pipefail

# Unified local + public CI/CD ship script for BuildBeacon.
# Updates version, runs tests, refreshes update-cadence charts, rebuilds & installs
# local /Applications/BuildBeacon.app + ~/.local/bin/buildbeacon, runs a public-repo
# privacy gate, and pushes main + version tag to trigger GitHub Releases & GitHub Pages.
#
# Usage:
#   ./scripts/ship.sh 0.3.0              # Full ship: bump, test, local install, commit, tag & push
#   ./scripts/ship.sh --local-only       # Rebuild & install local App + CLI without git commit/push
#   ./scripts/ship.sh --local-only --debug-app  # Install the Debug variant instead of Release
#   ./scripts/ship.sh 0.3.0 --skip-tag   # Bump, local install, commit & push main (no GitHub Release tag)
#   ./scripts/ship.sh 0.3.0 --dry-run    # Print planned actions without mutating files

# Both release entry points use the same Git checks. Run from the repo root.
check_release_inputs() {
  local allowed=(':(exclude)CHANGELOG.md' ':(exclude)Apps/macOS/BuildBeacon.xcodeproj/project.pbxproj')
  if ! git diff --quiet -- "${allowed[@]}" || ! git diff --cached --quiet -- "${allowed[@]}"; then
    echo "ERROR: Unrelated tracked changes. Only CHANGELOG.md and project.pbxproj may be dirty." >&2
    return 1
  fi
}

commit_release() {
  local file staged
  local excluded=()
  for file in Apps/macOS/BuildBeacon.xcodeproj/project.pbxproj CHANGELOG.md \
              docs/appcast.xml docs/changelog-activity.json assets/changelog-activity.svg; do
    if [[ -f "$file" && ! -L "$file" ]]; then
      git add -- "$file"
      excluded+=(":(exclude)$file")
    fi
  done
  if ! git diff --cached --quiet -- "${excluded[@]}"; then
    echo "ERROR: Unexpected staged changes. Aborting release." >&2
    return 1
  fi
  staged=$(git diff --cached --no-ext-diff --no-textconv --unified=0)
  [[ -n "$staged" ]] || return 0
  if grep -Ei '^\+.*(Desktop/ID|/(Users|home)/|\.agent-memory|[[:alnum:]_.+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}|BEGIN .*PRIVATE KEY|gh[pousr]_[[:alnum:]]{20,}|github_pat_|SPARKLE_ED_PRIVATE_KEY[[:space:]]*=)|^Binary files' <<< "$staged" >/dev/null; then
    echo "ERROR: Staged release diff contains private data, credentials or binary content." >&2
    return 1
  fi
  git commit -m "$1"
}

if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then return 0; fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/Apps/macOS/BuildBeacon.xcodeproj/project.pbxproj"
CLI_INSTALL_PATH="${BUILD_BEACON_CLI_PATH:-$HOME/.local/bin/buildbeacon}"
APP_INSTALL_PATH="${BUILD_BEACON_APP_PATH:-/Applications/BuildBeacon.app}"

VERSION=""
LOCAL_ONLY=0
SKIP_TAG=0
DRY_RUN=0
BUILD_CONFIG="Release"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local-only) LOCAL_ONLY=1; shift ;;
    --skip-tag) SKIP_TAG=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --debug-app) BUILD_CONFIG="Debug"; shift ;;
    --release-app) BUILD_CONFIG="Release"; shift ;;
    -h|--help)
      sed -n '3,14p' "$0"
      exit 0
      ;;
    *)
      if [[ -z "$VERSION" ]]; then
        VERSION="${1#v}"
      else
        echo "Unknown argument: $1" >&2
        exit 1
      fi
      shift
      ;;
  esac
done

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

cd "$ROOT"

echo "==> BuildBeacon Unified Ship (local + public)"

if [[ "$LOCAL_ONLY" -eq 0 || -n "$VERSION" ]]; then
  check_release_inputs
fi
if [[ "$LOCAL_ONLY" -eq 0 && "$DRY_RUN" -eq 0 && "$(git branch --show-current)" != main ]]; then
  echo "ERROR: Run public releases from main." >&2
  exit 1
fi

if [[ -n "$VERSION" ]]; then
  VERSION_ARGS=("$PROJECT" --bump "$VERSION")
  if [[ "$DRY_RUN" -eq 1 ]]; then
    VERSION_ARGS+=(--dry-run)
  fi
  NEXT_BUILD=$(python3 scripts/project-version.py "${VERSION_ARGS[@]}")
  echo "--> Bumping version to ${VERSION} (build ${NEXT_BUILD})"
fi

echo "--> Running BuildBeaconCore unit tests"
run bash -c "cd '$ROOT/Packages/BuildBeaconCore' && swift test"

echo "--> Building & installing local buildbeacon CLI -> $CLI_INSTALL_PATH"
run bash -c "cd '$ROOT/Packages/BuildBeaconCore' && swift build -c release"
run mkdir -p "$(dirname "$CLI_INSTALL_PATH")"
run rm -f "$CLI_INSTALL_PATH"
run cp "$ROOT/Packages/BuildBeaconCore/.build/release/buildbeacon" "$CLI_INSTALL_PATH"
run chmod +x "$CLI_INSTALL_PATH"
run codesign --force --sign - "$CLI_INSTALL_PATH"

echo "--> Building & installing local BuildBeacon.app ($BUILD_CONFIG) -> $APP_INSTALL_PATH"
DERIVED_LOCAL="$ROOT/.build/local-app"
run xcodebuild \
  -workspace "$ROOT/BuildBeacon.xcworkspace" \
  -scheme BuildBeacon \
  -configuration "$BUILD_CONFIG" \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_LOCAL" \
  build

BUILT_APP="$DERIVED_LOCAL/Build/Products/$BUILD_CONFIG/BuildBeacon.app"
if [[ "$DRY_RUN" -eq 0 ]]; then
  pkill -f "$APP_INSTALL_PATH/Contents/MacOS/BuildBeacon" 2>/dev/null || true
  sleep 0.4
  rm -rf "$APP_INSTALL_PATH"
  ditto "$BUILT_APP" "$APP_INSTALL_PATH"
  touch "$APP_INSTALL_PATH"
  open -g "$APP_INSTALL_PATH"
  if [[ -x "$HOME/.agents/scripts/test-display.sh" ]]; then
    "$HOME/.agents/scripts/test-display.sh" "BuildBeacon" >/dev/null 2>&1 || true
  fi
  echo "    Installed & relaunched $APP_INSTALL_PATH"
fi

if [[ "$LOCAL_ONLY" -eq 1 ]]; then
  echo "==> Local update complete (--local-only)."
  exit 0
fi

echo "--> Refreshing Update Cadence chart & JSON"
run node "$ROOT/scripts/update-changelog-chart.mjs"
run commit_release "Release BuildBeacon ${VERSION:-update}"

echo "--> Pushing main to origin (triggers CI & GitHub Pages)"
run git push origin main

if [[ -n "$VERSION" && "$SKIP_TAG" -eq 0 ]]; then
  TAG="v${VERSION}"
  echo "--> Creating & pushing release tag $TAG (triggers GitHub Release macOS bundle)"
  run git tag -a "$TAG" -m "BuildBeacon $TAG"
  run git push origin "$TAG"
fi

echo "==> Done! Local app, CLI, GitHub main, Pages, and Release pipeline are in sync."
