#!/usr/bin/env bash
# Builds the release installers in build/out:
#   Oust-<version>.dmg, Oust-<version>.zip and SHA256SUMS.txt
#
# Signs ad hoc unless APPLE_SIGNING_IDENTITY names a Developer ID certificate in the keychain.
# With APPLE_ID, APPLE_PASSWORD and APPLE_TEAM_ID set too, it also notarizes.
set -euo pipefail
cd "$(dirname "$0")/.."

version="$(scripts/version.sh)"
identity="${APPLE_SIGNING_IDENTITY:--}"
out=build/out
app=build/release/Build/Products/Release/Oust.app
rm -rf "$out"
mkdir -p "$out"

xcodegen generate --quiet
xcodebuild -project Oust.xcodeproj -scheme Oust -configuration Release -derivedDataPath build/release \
  -destination "generic/platform=macOS" CODE_SIGNING_ALLOWED=NO -quiet build

archs=" $(lipo -archs "$app/Contents/MacOS/Oust") "
[[ "$archs" == *" arm64 "* && "$archs" == *" x86_64 "* ]] || { echo "not universal:$archs" >&2; exit 1; }

options=(--force --options runtime --sign "$identity")
[[ "$identity" == - ]] || options+=(--timestamp)
codesign "${options[@]}" --entitlements Oust/Oust.entitlements "$app"
codesign --verify --deep --strict "$app"

notarize() {
  xcrun notarytool submit "$1" --apple-id "$APPLE_ID" --password "$APPLE_PASSWORD" --team-id "$APPLE_TEAM_ID" --wait
}
notarizing=false
[[ "$identity" == - || -z "${APPLE_ID:-}" ]] || notarizing=true

if $notarizing; then
  ditto -c -k --keepParent "$app" build/notarize.zip
  notarize build/notarize.zip
  xcrun stapler staple "$app"
fi
ditto -c -k --keepParent "$app" "$out/Oust-$version.zip"

# dmgbuild lays out the window; it stays in build/ and is not part of the app.
if [[ ! -x build/venv/bin/dmgbuild ]]; then
  python3 -m venv build/venv
  build/venv/bin/pip install --quiet --disable-pip-version-check dmgbuild==2.0.0
fi
build/venv/bin/dmgbuild -s scripts/dmg-settings.py -D app="$app" "Oust $version" "$out/Oust-$version.dmg" > /dev/null

# What people get is the copy in the disk image, so check that one.
mount="$(mktemp -d)"
hdiutil attach -nobrowse -readonly -quiet -mountpoint "$mount" "$out/Oust-$version.dmg"
verified=true
codesign --verify --deep --strict "$mount/Oust.app" || verified=false
hdiutil detach -quiet "$mount"
$verified || { echo "the app in the disk image has a broken signature" >&2; exit 1; }

if $notarizing; then
  codesign --sign "$identity" --timestamp "$out/Oust-$version.dmg"
  notarize "$out/Oust-$version.dmg"
  xcrun stapler staple "$out/Oust-$version.dmg"
fi

(cd "$out" && shasum -a 256 Oust-* > SHA256SUMS.txt && cat SHA256SUMS.txt)
