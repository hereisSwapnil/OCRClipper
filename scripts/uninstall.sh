#!/bin/bash
# Removes the installed app, its login item, preferences, and log.
set -euo pipefail

APP="$HOME/Applications/OCRClipper.app"

if pgrep -x OCRClipper >/dev/null 2>&1; then
    pkill -x OCRClipper || true
    sleep 0.5
fi

if [[ -x "$APP/Contents/MacOS/OCRClipper" ]]; then
    "$APP/Contents/MacOS/OCRClipper" --unregister-login-item >/dev/null 2>&1 || true
fi

rm -rf "$APP"
rm -f "$HOME/Library/Logs/OCRClipper.log"
rm -rf "$HOME/Library/Caches/com.swapnil.ocrclipper"
defaults delete com.swapnil.ocrclipper >/dev/null 2>&1 || true

echo "Uninstalled OCR Clipper"
