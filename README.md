# OCR Clipper

![OCR Clipper logo](Resources/OCRClipperIcon.png)

> A fast, private macOS menu-bar utility that turns any screen selection into editable text.

Press **⌥ O**, drag over text anywhere on your screen, and OCR Clipper copies the result to your clipboard. Paste it with **⌘ V** in any app.

OCR Clipper runs locally with Apple’s Vision framework. There are no network calls, accounts, API keys, or cloud uploads.

## Features

- Global **⌥ O** hotkey for quick screen-region capture
- Offline OCR powered by Apple Vision
- Reading-order reconstruction for multi-line selections
- Automatic clipboard copy with a menu-bar status indicator
- Menu-bar fallback when the global hotkey is unavailable
- Launch-at-login support
- Built-in Screen Recording permission guidance
- Headless OCR mode for testing and automation
- No OCR text or screenshots written to permanent storage

## Requirements

- macOS 13 Ventura or later
- Apple Silicon or Intel Mac
- Xcode Command Line Tools, for building from source

## Install from source

```sh
./scripts/install.sh
```

This builds an app bundle, installs it at `~/Applications/OCRClipper.app`, registers it as a login item, and launches it. Use `./scripts/install.sh --no-launch` to skip launching.

The local build is ad-hoc signed. Rebuilding replaces the binary, so macOS may require Screen Recording approval again.

## Download a release

Download the latest private release from the repository’s [Releases](https://github.com/hereisSwapnil/OCRClipper/releases) page. Open the downloaded `OCRClipper-*.dmg`, drag the app to `~/Applications`, and launch it.

Releases are built on GitHub’s macOS runner by the tag-triggered release workflow. Each release runs the full test suite and packaged-app smoke test before publishing its DMG.

## First launch

1. Launch OCR Clipper.
2. Open **System Settings → Privacy & Security → Screen Recording** and enable OCR Clipper.
3. Restart OCR Clipper from its menu-bar menu if macOS requests it.
4. Press **⌥ O**, select text, and paste with **⌘ V**.

OCR Clipper does not require Accessibility, Automation, or Full Disk Access.

If Screen Recording appears enabled but capture is still blocked:

```sh
tccutil reset ScreenCapture com.swapnil.ocrclipper
open ~/Applications/OCRClipper.app
```

## Usage

Press **⌥ O**, or choose **Capture Text** from the menu-bar item, then drag around text. Press **Esc** to cancel. If no text is recognized, the clipboard is left unchanged.

## Headless OCR

```sh
build/OCRClipper.app/Contents/MacOS/OCRClipper --ocr /path/to/image.png
build/OCRClipper.app/Contents/MacOS/OCRClipper --login-item-status
build/OCRClipper.app/Contents/MacOS/OCRClipper --register-login-item
build/OCRClipper.app/Contents/MacOS/OCRClipper --unregister-login-item
```

## Development

```sh
./scripts/build.sh       # Build the application bundle
./scripts/test.sh        # Unit tests plus packaged-app smoke test
./scripts/smoke-test.sh  # Verify bundle, signature, and headless OCR
./scripts/uninstall.sh   # Remove the installed app and local state
```

## Architecture

```text
⌥ O / menu action → screencapture → temporary PNG
                  → Vision OCR → reading-order layout
                  → NSPasteboard.general
```

| Path | Purpose |
| --- | --- |
| `Sources/OCRClipperCore/` | Vision OCR, image preparation, and reading-order assembly |
| `Sources/OCRClipper/` | Menu-bar app, hotkey, screen capture, clipboard, logging, and login item |
| `Tests/OCRClipperCoreTests/` | OCR integration tests and layout unit tests |
| `Tests/fixtures/` | Packaged-app OCR fixture image |
| `Resources/` | App metadata and icon assets |
| `scripts/` | Build, DMG package, install, test, smoke-test, and uninstall commands |
| `.github/workflows/release.yml` | Automated tagged DMG release workflow |

Vision receives PNG-backed image URLs because some macOS versions reject otherwise valid raw `CGImage` pixel buffers with `CRImageReaderError`. Small interactive selections are upscaled before retrying, and temporary files are removed after recognition.

## Privacy

OCR is performed entirely on-device by Apple Vision. OCR Clipper does not send screenshots or recognized text over the network. Temporary capture files are deleted after processing, and logs intentionally exclude OCR content and image paths.

```sh
tail -f ~/Library/Logs/OCRClipper.log
```

## Troubleshooting

If OCR fails, confirm Screen Recording is enabled for the currently installed binary, restart the app, and inspect the log with `tail -80 ~/Library/Logs/OCRClipper.log`. If the hotkey is unavailable, use **Capture Text** from the menu-bar item.

## License

OCR Clipper is released under the [MIT License](LICENSE).
