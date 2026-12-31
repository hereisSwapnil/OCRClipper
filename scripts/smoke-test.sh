#!/bin/bash
# Verifies the app bundle, signature, and headless OCR path.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/scripts/build.sh" >/dev/null

APP="$ROOT/build/OCRClipper.app"
BINARY="$APP/Contents/MacOS/OCRClipper"
FIXTURE="$ROOT/Tests/fixtures/ocr-sample.png"

/usr/bin/plutil -lint "$APP/Contents/Info.plist" >/dev/null
/usr/bin/codesign --verify --deep --strict "$APP"
echo "Bundle plist and signature: OK"

OCR_OUTPUT="$("$BINARY" --ocr "$FIXTURE")"
echo "Headless OCR output:"
echo "$OCR_OUTPUT"

grep -q "Hello OCR 123" <<<"$OCR_OUTPUT"
grep -q "Clipboard ready" <<<"$OCR_OUTPUT"
echo "Smoke test passed"
