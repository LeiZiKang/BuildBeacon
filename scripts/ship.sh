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
#   ./scripts/ship.sh 0.3.0 --skip-tag   # Bump, local install, commit & push main (no GitHub Release tag)
#   ./scripts/ship.sh 0.3.0 --dry-run    # Print planned actions without mutating files

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_YML="$ROOT/Apps/macOS/project.yml"
CLI_INSTALL_PATH="${BUILD_BEACON_CLI_PATH:-$HOME/.local/bin/buildbeacon}"
APP_INSTALL_PATH="${BUILD_BEACON_APP_PATH:-/Applications/BuildBeacon.app}"

VERSION=""
LOCAL_ONLY=0
SKIP_TAG=0
DRY_RUN=0
BUILD_CONFIG="Debug"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local-only) LOCAL_ONLY=1; shift ;;
    --skip-tag) SKIP_TAG=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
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

if [[ -n "$VERSION" ]]; then
  CURRENT_BUILD=$(awk '/CURRENT_PROJECT_VERSION:/ { gsub(/"/, "", $2); print $2 }' "$PROJECT_YML")
  NEXT_BUILD=$((CURRENT_BUILD + 1))
  echo "--> Bumping version to ${VERSION} (build ${NEXT_BUILD})"
  if [[ "$DRY_RUN" -eq 0 ]]; then
    python3 - "$PROJECT_YML" "$VERSION" "$NEXT_BUILD" <<'PY'
import re, sys
path, ver, build = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, "r", encoding="utf-8").read()
text = re.sub(r'MARKETING_VERSION:\s*"[^"]+"', f'MARKETING_VERSION: "{ver}"', text)
text = re.sub(r'CURRENT_PROJECT_VERSION:\s*"[^"]+"', f'CURRENT_PROJECT_VERSION: "{build}"', text)
open(path, "w", encoding="utf-8").write(text)
PY
  fi
fi

echo "--> Generating Xcode project via XcodeGen"
run bash -c "cd '$ROOT/Apps/macOS' && xcodegen generate"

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
  echo "    Installed & relaunched $APP_INSTALL_PATH"
fi

if [[ -f "$ROOT/scripts/update-changelog-chart.mjs" ]] && command -v node >/dev/null 2>&1; then
  echo "--> Refreshing Update Cadence chart & JSON"
  run node "$ROOT/scripts/update-changelog-chart.mjs"
fi

if [[ "$LOCAL_ONLY" -eq 1 ]]; then
  echo "==> Local update complete (--local-only)."
  exit 0
fi

echo "--> Running public-repo privacy gate"
if [[ "$DRY_RUN" -eq 0 ]]; then
  if git diff | grep -iE 'Desktop/ID|/Users/[a-zA-Z0-9._-]+/|@qq\.com|@gmail\.com|@icloud\.com|BEGIN PRIVATE KEY' >/dev/null; then
    echo "ERROR: Privacy gate matched forbidden personal/secret content in git diff!" >&2
    exit 1
  fi
fi

if [[ -n "$(git status --porcelain)" ]]; then
  COMMIT_MSG="Release BuildBeacon ${VERSION:-update}"
  echo "--> Committing changes: $COMMIT_MSG"
  run git add -A
  run git commit -m "$COMMIT_MSG"
fi

echo "--> Pushing main to origin (triggers CI & GitHub Pages)"
run git push origin main

if [[ -n "$VERSION" && "$SKIP_TAG" -eq 0 ]]; then
  TAG="v${VERSION}"
  echo "--> Creating & pushing release tag $TAG (triggers GitHub Release macOS bundle)"
  run git tag -a "$TAG" -m "BuildBeacon $TAG"
  run git push origin "$TAG"
fi

echo "==> Done! Local app, CLI, GitHub main, Pages, and Release pipeline are in sync."
