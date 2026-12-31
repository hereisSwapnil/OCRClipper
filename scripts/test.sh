#!/bin/bash
# Runs the unit/integration tests and the packaged-app smoke test.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

swift test
"$ROOT/scripts/smoke-test.sh"
