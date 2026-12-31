#!/bin/bash
# Builds build/OCRClipper.app from the Swift package.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

CONFIGURATION="${CONFIGURATION:-release}"
APP_VERSION="${APP_VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
swift build -c "$CONFIGURATION" --product OCRClipper >/dev/null
BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"

APP="$ROOT/build/OCRClipper.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/OCRClipper" "$APP/Contents/MacOS/OCRClipper"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleShortVersionString -string "$APP_VERSION" "$APP/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$APP/Contents/Info.plist"
ICONSET="$ROOT/build/OCRClipperIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for SIZE in 16 32 128 256 512; do
    /usr/bin/sips -z "$SIZE" "$SIZE" "$ROOT/Resources/OCRClipperIcon.png" --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null
    DOUBLE_SIZE=$((SIZE * 2))
    /usr/bin/sips -z "$DOUBLE_SIZE" "$DOUBLE_SIZE" "$ROOT/Resources/OCRClipperIcon.png" --out "$ICONSET/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/OCRClipperIcon.icns"
chmod 755 "$APP/Contents/MacOS/OCRClipper"

/usr/bin/plutil -lint "$APP/Contents/Info.plist" >/dev/null
/usr/bin/codesign --force --deep --sign - "$APP" >/dev/null

echo "Built $APP"
