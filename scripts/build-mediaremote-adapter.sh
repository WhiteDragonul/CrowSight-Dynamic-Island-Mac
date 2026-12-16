#!/usr/bin/env bash
# Builds MediaRemoteAdapter.framework (universal) from the vendored sources, without CMake.
# Usage: scripts/build-mediaremote-adapter.sh <output-dir>
set -euo pipefail
cd "$(dirname "$0")/.."
SRC="ThirdParty/mediaremote-adapter"
OUT="${1:-.build/adapter}"
FW="$OUT/MediaRemoteAdapter.framework"

rm -rf "$FW"
mkdir -p "$FW/Versions/A/Resources"
clang -dynamiclib -fobjc-arc -fvisibility=default -arch arm64 -arch x86_64 \
  -mmacosx-version-min=14.0 -O2 \
  -I "$SRC/include" -I "$SRC/src" \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name "@rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter" \
  "$SRC"/src/adapter/*.m "$SRC"/src/private/MediaRemote.m "$SRC"/src/utility/*.m \
  -o "$FW/Versions/A/MediaRemoteAdapter"

cat > "$FW/Versions/A/Resources/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleIdentifier</key><string>com.crowsight.island.MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleVersion</key><string>0.1.0</string>
</dict></plist>
PLIST
ln -s A "$FW/Versions/Current"
ln -s Versions/Current/MediaRemoteAdapter "$FW/MediaRemoteAdapter"
ln -s Versions/Current/Resources "$FW/Resources"
codesign --force --sign - "$FW"
echo "$FW"
