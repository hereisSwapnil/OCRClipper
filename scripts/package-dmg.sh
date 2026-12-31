#!/bin/bash
# Builds a distributable OCR Clipper DMG.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-${APP_VERSION:-1.0.0}}"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/dist}"
DMG="$OUTPUT_DIR/OCRClipper-$VERSION.dmg"

APP_VERSION="$VERSION" BUILD_NUMBER="${BUILD_NUMBER:-1}" "$ROOT/scripts/build.sh"
mkdir -p "$OUTPUT_DIR"
rm -f "$DMG"

/usr/bin/hdiutil create \
    -volname "OCR Clipper $VERSION" \
    -srcfolder "$ROOT/build/OCRClipper.app" \
    -ov \
    -format UDZO \
    "$DMG" >/dev/null

/usr/bin/codesign --verify --deep --strict "$ROOT/build/OCRClipper.app"
echo "Created $DMG"
