#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-$ROOT_DIR/docs/assets}"

echo "Building debug binary with showcase capture harness..."
cd "$ROOT_DIR"
swift build

echo "Clearing stale showcase screenshots in $OUT_DIR..."
rm -f "$OUT_DIR"/screenshot-*.png

echo "Capturing 5 real macOS Liquid Glass screenshots..."
WHATSUP_CAPTURE_DIR="$OUT_DIR" "$ROOT_DIR/.build/debug/WhatsUp"
