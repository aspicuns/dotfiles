#!/bin/bash
set -euo pipefail

geom="$(slurp)" || exit 0
text="$(grim -g "$geom" - | tesseract stdin stdout -l eng --quiet 2>/dev/null || true)"

if [ -n "$text" ]; then
    printf '%s' "$text" | wl-copy
    notify-send "ocr" "copied to clipboard"
else
    notify-send "ocr" "no text found"
fi
