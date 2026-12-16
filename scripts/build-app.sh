#!/usr/bin/env bash
# Builds "CrowSight Island.app" (universal: Apple silicon + Intel) and a .dmg in ./dist.
# Usage: scripts/build-app.sh [version]
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${1:-1.0.0}"
BUILD="$(date +%Y%m%d%H%M)"
APP_NAME="CrowSight Island"
EXEC="CrowSightIsland"
DIST="dist"
APP="$DIST/$APP_NAME.app"

echo "==> Building $EXEC $VERSION (universal)"
swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/$EXEC"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$EXEC"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"

echo "==> Bundling system-wide Now Playing adapter"
scripts/build-mediaremote-adapter.sh "$APP/Contents/Resources" > /dev/null
cp ThirdParty/mediaremote-adapter/bin/mediaremote-adapter.pl "$APP/Contents/Resources/"

echo "==> Generating icon"
ICONSET="$(mktemp -d)/AppIcon.iconset"
swift scripts/make-icon.swift Resources/AppIcon-source.png "$ICONSET" > /dev/null
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "==> Signing (ad-hoc)"
codesign --force --deep --sign - "$APP"

echo "==> Creating DMG"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
DMG="$DIST/CrowSight-Island-$VERSION.dmg"
rm -f "$DMG"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG" > /dev/null

echo "Done: $APP"
echo "      $DMG"
