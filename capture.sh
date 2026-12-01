#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CAPTURE_URL="${CAPTURE_URL:?Set CAPTURE_URL to the exact URL to capture.}"
CAPTURE_DIR="${CAPTURE_DIR:?Set CAPTURE_DIR to the evidence output directory.}"
RUNTIME_DIR="${RUNTIME_DIR:?RUNTIME_DIR is required for the browser capture runtime.}"
CAPTURE_SCRIPT="$RUNTIME_DIR/scripts/default-capture.mjs"

run_timed() {
  /usr/bin/time -p "$@"
}

[[ -f "$CAPTURE_SCRIPT" ]] || { echo "Capture runtime not found: $CAPTURE_SCRIPT" >&2; exit 1; }
run_timed mkdir -p "$CAPTURE_DIR"
printf 'Capturing exact URL: %s\nEvidence directory: %s\n' "$CAPTURE_URL" "$CAPTURE_DIR"

# The runtime opens and closes its own Chromium instance and writes the required
# final-desktop.png and final-mobile.png files. Strict mode makes browser-side
# rendering errors fail the capture rather than silently accepting bad evidence.
run_timed env CAPTURE_STRICT=1 CAPTURE_URL="$CAPTURE_URL" CAPTURE_DIR="$CAPTURE_DIR" node "$CAPTURE_SCRIPT"
