#!/usr/bin/env bash
set -euo pipefail

# Local Universal + Developer ID + Apple Notarized + Sparkle 2 release publisher.
# Use whenever GitHub Actions macOS runners fail or time out twice.
#
# Prerequisites (one-time per Mac):
#   - Developer ID Application certificate in login keychain
#   - `xcrun notarytool store-credentials buildbeacon-notary --key <p8> --key-id <id> --issuer <issuer>`
#   - Optional local Sparkle key (SPARKLE_ED_KEY_FILE, SPARKLE_ED_PRIVATE_KEY or login keychain)
#   - `gh auth status` authenticated
#
# Usage:
#   ./scripts/release-local.sh 0.5.8          # Full local notarized release + GitHub Release + appcast.xml
#   ./scripts/release-local.sh --republish 0.5.7  # Re-package & upload an already-bumped version tag

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/scripts/ship.sh"
PROJECT="$ROOT/Apps/macOS/BuildBeacon.xcodeproj/project.pbxproj"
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

check_release_inputs
if [[ "$(git branch --show-current)" != main ]]; then
  echo "ERROR: Run public releases from main." >&2
  exit 1
fi
REMOTE_TAG=$(git ls-remote --tags origin "refs/tags/$TAG")
if [[ "$REPUBLISH" -eq 0 ]]; then
  if [[ -n "$REMOTE_TAG" ]] || git show-ref --verify --quiet "refs/tags/$TAG"; then
    echo "ERROR: Tag $TAG already exists. Use --republish to replace release assets." >&2
    exit 1
  fi
  BUILD_NUM=$(python3 scripts/project-version.py "$PROJECT" --bump "$VERSION")
else
  BUILD_NUM=$(python3 scripts/project-version.py "$PROJECT" --expect "$VERSION")
fi
echo "==> Local Notarized Universal Release: ${TAG} (build ${BUILD_NUM})"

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
CLI_DMG="buildbeacon-cli-${TAG}-macOS.dmg"
ditto -c -k --sequesterRsrc --keepParent "$APP_SRC" "$STAGE/dist/${SPARKLE_ZIP}"
(cd "$STAGE_CLI" && ditto -c -k --sequesterRsrc . "$STAGE/dist/${CLI_ZIP}")
echo "--> Submitting Universal CLI zip to Apple Notary (${NOTARY_PROFILE})"
xcrun notarytool submit "$STAGE/dist/${CLI_ZIP}" --keychain-profile "$NOTARY_PROFILE" --wait

echo "--> Signing and notarizing the Universal CLI disk image"
DMG_PATH="$STAGE/dist/$CLI_DMG"
hdiutil create -volname "BuildBeacon CLI" -srcfolder "$STAGE_CLI" -format UDZO "$DMG_PATH"
codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG_PATH"
codesign --verify --strict "$DMG_PATH"
xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"
(cd "$STAGE/dist" && shasum -a 256 "$SPARKLE_ZIP" "$CLI_ZIP" "$CLI_DMG" > SHA256SUMS.txt)

ARCHIVE="$STAGE/dist/$SPARKLE_ZIP"
SIGNER="$ROOT/scripts/sparkle-ed25519.mjs"
HASH=$(awk 'NR == 1 {print $1}' "$STAGE/dist/SHA256SUMS.txt")
SIGN_ARGS=(--archive "$ARCHIVE" --expected-sha256 "$HASH" --info-plist "$ROOT/Apps/macOS/Resources/Info.plist")
SIG_LINE=""
if [[ -n "${SPARKLE_ED_KEY_FILE:-}" ]]; then
  SIG_LINE=$(node "$SIGNER" sign "${SIGN_ARGS[@]}" --key-file "$SPARKLE_ED_KEY_FILE")
elif [[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
  SIG_LINE=$(node "$SIGNER" sign "${SIGN_ARGS[@]}")
else
  SIGN_UPDATE=$(find "$DERIVED/SourcePackages/artifacts" -name sign_update -not -path "*old_dsa*" 2>/dev/null | sed -n '1p' || true)
  if [[ -x "$SIGN_UPDATE" ]]; then
    SIG_LINE=$("$SIGN_UPDATE" "$ARCHIVE" 2>/dev/null) || SIG_LINE=""
  fi
fi

ED_SIG=$(sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' <<< "$SIG_LINE")
if [[ -n "$ED_SIG" ]] && node "$ROOT/scripts/sparkle-ed25519.mjs" verify "${SIGN_ARGS[@]}" --signature "$ED_SIG"; then
  node "$ROOT/scripts/generate-appcast.mjs" \
    --version "$VERSION" --build "$BUILD_NUM" \
    --zip-url "https://github.com/${REPO_SLUG}/releases/download/${TAG}/${SPARKLE_ZIP}" \
    --length "$(stat -f %z "$ARCHIVE")" --ed-signature "$ED_SIG" --out "$ROOT/docs/appcast.xml"
  python3 -c "import xml.etree.ElementTree as ET; ET.parse('docs/appcast.xml')"
  node "$ROOT/scripts/update-changelog-chart.mjs"
else
  echo "Local Sparkle key does not match SUPublicEDKey; uploading notarized archives first so GitHub Actions publish-appcast signs with SPARKLE_ED_PRIVATE_KEY on ubuntu-latest"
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

open -g /Applications/BuildBeacon.app
if [[ -x "$HOME/.agents/scripts/test-display.sh" ]]; then
  "$HOME/.agents/scripts/test-display.sh" "BuildBeacon" >/dev/null 2>&1 || true
fi

commit_release "Release BuildBeacon ${VERSION} (local notarized)"
git push origin main

# Finish all uploads before triggering the tag workflow, including on retries.
echo "--> Uploading notarized release assets to GitHub Release $TAG"
ASSETS=("$ARCHIVE" "$STAGE/dist/$CLI_ZIP" "$DMG_PATH" "$STAGE/dist/SHA256SUMS.txt")
if gh release view "$TAG" -R "$REPO_SLUG" >/dev/null 2>&1; then
  gh release upload "$TAG" -R "$REPO_SLUG" --clobber "${ASSETS[@]}"
else
  gh release create "$TAG" -R "$REPO_SLUG" --draft --target "$(git rev-parse HEAD)" \
    --title "BuildBeacon $TAG" --generate-notes "${ASSETS[@]}"
fi

if [[ -n "$REMOTE_TAG" ]]; then
  # Pushing an unchanged tag would not trigger another run.
  gh workflow run release.yml -R "$REPO_SLUG" --ref main -f "tag=$TAG"
else
  if ! git show-ref --verify --quiet "refs/tags/$TAG"; then
    git tag -a "$TAG" -m "BuildBeacon $TAG"
  fi
  git push origin "refs/tags/$TAG"
fi

echo "==> Uploaded $TAG. GitHub Actions will finish publishing the release."
