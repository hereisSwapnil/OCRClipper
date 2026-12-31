#!/bin/bash
# Builds OCRClipper, installs it into ~/Applications, and launches it.
# Usage: scripts/install.sh [--no-launch]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST_DIR="$HOME/Applications"
DEST_APP="$DEST_DIR/OCRClipper.app"
LAUNCH=1

if [[ "${1:-}" == "--no-launch" ]]; then
    LAUNCH=0
fi

"$ROOT/scripts/build.sh"

mkdir -p "$DEST_DIR"

# Stop any previous copy before replacing it.
if pgrep -x OCRClipper >/dev/null 2>&1; then
    pkill -x OCRClipper || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -x OCRClipper >/dev/null 2>&1 || break
        sleep 0.2
    done
fi

rm -rf "$DEST_APP"
/usr/bin/ditto "$ROOT/build/OCRClipper.app" "$DEST_APP"
/usr/bin/codesign --verify --deep --strict "$DEST_APP"

echo "Installed $DEST_APP"

# Register from the installed location so the app comes back after a reboot.
if "$DEST_APP/Contents/MacOS/OCRClipper" --register-login-item >/dev/null 2>&1; then
    echo "Launch at Login enabled"
else
    echo "Note: enable Launch at Login from the menu bar after launching"
fi

# This local build is ad-hoc signed, so its Screen Recording permission is tied
# to the binary hash. Clear any stale record for the old build; macOS will prompt
# for the new build on next launch.
/usr/bin/tccutil reset ScreenCapture com.swapnil.ocrclipper >/dev/null 2>&1 || true

if [[ "$LAUNCH" -eq 1 ]]; then
    /usr/bin/open "$DEST_APP"
    echo "Launched OCR Clipper"
fi
