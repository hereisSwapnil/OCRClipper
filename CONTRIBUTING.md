# Contributing to OCR Clipper

OCR Clipper is a Swift Package for macOS 13 or later. Install the Xcode Command Line Tools, then run:

```sh
./scripts/test.sh
```

Please keep changes focused, add tests for OCR/layout/capture behavior, and never log OCR text, image contents, or image paths. Use Conventional Commit messages such as `fix(ocr): handle narrow selections`.

OCR must remain offline. Do not add network calls, telemetry, or persistent screenshot/OCR storage without an explicit product decision and documentation update.
