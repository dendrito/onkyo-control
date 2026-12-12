#!/usr/bin/env bash
# Builds the webapp and gzips it into firmware/esp32-bridge/data for LittleFS.
# The rendering engine (CanvasKit) loads from Google's CDN, so the browser
# needs internet access; everything else is served by the ESP32.
set -euo pipefail
cd "$(dirname "$0")/.."
(cd app && flutter build web --release -o build/web-esp32)
out=firmware/esp32-bridge/data
rm -rf "$out" && mkdir -p "$out"
src=app/build/web-esp32
( cd "$src" && find . -type f \
    ! -path './canvaskit/*' ! -name '*.symbols' ! -name '*.map' ! -name 'NOTICES' -print0 ) |
  while IFS= read -r -d '' f; do
    mkdir -p "$out/$(dirname "$f")"
    gzip -9 -c "$src/$f" > "$out/$f.gz"
  done
du -sh "$out"
