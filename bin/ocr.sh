#!/bin/bash
set -euo pipefail

tmp="$(mktemp /tmp/ocr-XXXXXX.png)"
trap 'rm -f "$tmp"' EXIT

geom="$(slurp)" || exit 0
grim -g "$geom" "$tmp"
text="$(tesseract "$tmp" stdout -l eng --psm 6 --quiet 2>/dev/null | sed '/^[[:space:]]*$/d' || true)"

if [ -n "$text" ]; then
    printf '%s' "$text" | wl-copy
    notify-send "ocr" "copied to clipboard"
else
    notify-send "ocr" "no text found"
fi
