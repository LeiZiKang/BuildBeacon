#!/usr/bin/env bash
set -euo pipefail

# Local 60-second Universal + Developer ID + Apple Notarized + Sparkle 2 release publisher.
# Use whenever GitHub Actions macOS runners fail or time out twice.
#
# Prerequisites (one-time per Mac):
#   - Developer ID Application certificate in login keychain
#   - `xcrun notarytool store-credentials buildbeacon-notary --key <p8> --key-id <id> --issuer <issuer>`
#   - Sparkle Ed25519 key in login keychain (or SPARKLE_ED_KEY_FILE env var)
#   - `gh auth status` authenticated
#
# Usage:
#   ./scripts/release-local.sh 0.5.8          # Full local notarized release + GitHub Release + appcast.xml
#   ./scripts/release-local.sh --republish 0.5.7  # Re-package & upload an already-bumped version tag

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_YML="$ROOT/Apps/macOS/project.yml"
NOTARY_PROFILE="${BUILD_BEACON_NOTARY_PROFILE:-buildbeacon-notary}"
SIGN_IDENTITY="${BUILD_BEACON_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { print $2; exit }')}"
REPO_SLUG="${BUILD_BEACON_REPO_SLUG:-LeiZiKang/BuildBeacon}"

REPUBLISH=0
VERSION=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --republish) REPUBLISH=1; shift ;;
    -h|--help) sed -n '3,16p' "$0"; exit 0 ;;
    *) VERSION="${1#v}"; shift ;;
  esac
done

if [[ -z "$VERSION" ]]; then
  echo "Usage: $0 [--republish] <version>" >&2
  exit 1
fi
if [[ -z "$SIGN_IDENTITY" ]]; then
  echo "ERROR: No Developer ID Application identity found in Keychain." >&2
  exit 1
fi

TAG="v${VERSION}"
cd "$ROOT"

if [[ "$REPUBLISH" -eq 0 ]]; then
  CURRENT_BUILD=$(awk '/CURRENT_PROJECT_VERSION:/ { gsub(/"/, "", $2); print $2 }' "$PROJECT_YML")
  NEXT_BUILD=$((CURRENT_BUILD + 1))
  echo "==> Bumping version to ${VERSION} (build ${NEXT_BUILD})"
  python3 - "$PROJECT_YML" "$VERSION" "$NEXT_BUILD" <<'PY'
import re, sys
path, ver, build = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, "r", encoding="utf-8").read()
text = re.sub(r'MARKETING_VERSION:\s*"[^"]+"', f'MARKETING_VERSION: "{ver}"', text)
text = re.sub(r'CURRENT_PROJECT_VERSION:\s*"[^"]+"', f'CURRENT_PROJECT_VERSION: "{build}"', text)
open(path, "w", encoding="utf-8").write(text)
PY
fi

BUILD_NUM=$(awk '/CURRENT_PROJECT_VERSION:/ { gsub(/"/, "", $2); print $2 }' "$PROJECT_YML")
echo "==> Local Notarized Universal Release: ${TAG} (build ${BUILD_NUM})"

(cd "$ROOT/Apps/macOS" && xcodegen generate)
(cd "$ROOT/Packages/BuildBeaconCore" && swift test)

echo "--> Building Universal CLI (arm64 + x86_64)"
(cd "$ROOT/Packages/BuildBeaconCore" && swift build -c release --arch arm64 --arch x86_64)
CLI_BIN_DIR=$(cd "$ROOT/Packages/BuildBeaconCore" && swift build -c release --arch arm64 --arch x86_64 --show-bin-path)
CLI_SRC="${CLI_BIN_DIR}/buildbeacon"
lipo -info "$CLI_SRC"

echo "--> Building Universal Release BuildBeacon.app (arm64 + x86_64)"
DERIVED="$ROOT/.build/local-release"
xcodebuild \
  -workspace "$ROOT/BuildBeacon.xcworkspace" \
  -scheme BuildBeacon \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$DERIVED" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  ENABLE_HARDENED_RUNTIME=YES \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

STAGE="$(mktemp -d /tmp/buildbeacon-release.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT

APP_SRC="$STAGE/BuildBeacon.app"
ditto "$DERIVED/Build/Products/Release/BuildBeacon.app" "$APP_SRC"
lipo -info "$APP_SRC/Contents/MacOS/BuildBeacon"

echo "--> Signing Sparkle 2 components & BuildBeacon.app inside-out"
SPARKLE_FW="$APP_SRC/Contents/Frameworks/Sparkle.framework"
for comp in \
  "$SPARKLE_FW/Versions/B/XPCServices/Installer.xpc" \
  "$SPARKLE_FW/Versions/B/XPCServices/Downloader.xpc" \
  "$SPARKLE_FW/Versions/B/Updater.app" \
  "$SPARKLE_FW/Versions/B/Autoupdate" \
  "$SPARKLE_FW" \
  "$APP_SRC"
do
  if [[ -e "$comp" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$comp"
  fi
done
codesign --verify --deep --strict --verbose=2 "$APP_SRC"

STAGE_CLI="$STAGE/cli"
mkdir -p "$STAGE_CLI" "$STAGE/dist"
cp "$CLI_SRC" "$STAGE_CLI/buildbeacon"
chmod +x "$STAGE_CLI/buildbeacon"
cp "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$STAGE_CLI/"
codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$STAGE_CLI/buildbeacon"

echo "--> Submitting BuildBeacon.app to Apple Notary (${NOTARY_PROFILE})"
NOTARY_ZIP="$STAGE/BuildBeacon-notary.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP_SRC" "$NOTARY_ZIP"
xcrun notarytool submit "$NOTARY_ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$APP_SRC"
xcrun stapler validate "$APP_SRC"
spctl --assess --type execute --verbose=4 "$APP_SRC"

SPARKLE_ZIP="BuildBeacon-${TAG}-macOS.zip"
CLI_ZIP="buildbeacon-cli-${TAG}-macOS.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP_SRC" "$STAGE/dist/${SPARKLE_ZIP}"
(cd "$STAGE_CLI" && ditto -c -k --sequesterRsrc . "$STAGE/dist/${CLI_ZIP}")
echo "--> Submitting Universal CLI zip to Apple Notary (${NOTARY_PROFILE})"
xcrun notarytool submit "$STAGE/dist/${CLI_ZIP}" --keychain-profile "$NOTARY_PROFILE" --wait
(cd "$STAGE/dist" && shasum -a 256 "${SPARKLE_ZIP}" "${CLI_ZIP}" > SHA256SUMS.txt)

SIGN_UPDATE=$(find "$DERIVED/SourcePackages/artifacts" "$ROOT/.build/local-app/SourcePackages/artifacts" -name "sign_update" -not -path "*old_dsa*" 2>/dev/null | head -n 1)
if [[ -z "$SIGN_UPDATE" ]]; then
  echo "ERROR: Sparkle sign_update binary not found." >&2
  exit 1
fi
echo "--> Generating Sparkle Ed25519 signature"
if [[ -n "${SPARKLE_ED_KEY_FILE:-}" ]]; then
  SIG_LINE=$("$SIGN_UPDATE" --ed-key-file "$SPARKLE_ED_KEY_FILE" "$STAGE/dist/${SPARKLE_ZIP}")
else
  SIG_LINE=$("$SIGN_UPDATE" "$STAGE/dist/${SPARKLE_ZIP}")
fi
ED_SIG=$(echo "$SIG_LINE" | sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p')
LENGTH=$(echo "$SIG_LINE" | sed -n 's/.*length="\([^"]*\)".*/\1/p')

node "$ROOT/scripts/generate-appcast.mjs" \
  --version "$VERSION" \
  --build "$BUILD_NUM" \
  --zip-url "https://github.com/${REPO_SLUG}/releases/download/${TAG}/${SPARKLE_ZIP}" \
  --length "$LENGTH" \
  --ed-signature "$ED_SIG" \
  --out "$ROOT/docs/appcast.xml"

if [[ -f "$ROOT/scripts/update-changelog-chart.mjs" ]]; then
  node "$ROOT/scripts/update-changelog-chart.mjs"
fi

echo "--> Installing notarized ${TAG} locally"
pkill -f "/Applications/BuildBeacon.app/Contents/MacOS/BuildBeacon" 2>/dev/null || true
sleep 0.4
rm -rf /Applications/BuildBeacon.app
ditto "$APP_SRC" /Applications/BuildBeacon.app
touch /Applications/BuildBeacon.app
mkdir -p "$HOME/.local/bin"
rm -f "$HOME/.local/bin/buildbeacon"
cp "$STAGE_CLI/buildbeacon" "$HOME/.local/bin/buildbeacon"
chmod +x "$HOME/.local/bin/buildbeacon"

if [[ -n "$(git status --porcelain)" ]]; then
  git add -A
  git commit -m "Release BuildBeacon ${VERSION} (local notarized)"
  git push origin main
fi

if ! git rev-parse "$TAG" >/dev/null 2>&1; then
  git tag -a "$TAG" -m "BuildBeacon ${TAG}"
  git push origin "$TAG"
fi

echo "--> Uploading notarized release assets to GitHub Release ${TAG}"
if gh release view "$TAG" -R "$REPO_SLUG" >/dev/null 2>&1; then
  gh release upload "$TAG" -R "$REPO_SLUG" --clobber \
    "$STAGE/dist/${SPARKLE_ZIP}" \
    "$STAGE/dist/${CLI_ZIP}" \
    "$STAGE/dist/SHA256SUMS.txt"
else
  gh release create "$TAG" -R "$REPO_SLUG" \
    --title "BuildBeacon ${TAG}" \
    --generate-notes \
    "$STAGE/dist/${SPARKLE_ZIP}" \
    "$STAGE/dist/${CLI_ZIP}" \
    "$STAGE/dist/SHA256SUMS.txt"
fi

echo "==> Local notarized release ${TAG} complete!"
