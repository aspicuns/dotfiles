#!/bin/bash
set -euo pipefail

word="$(rofi -dmenu -p "dict" -l 0)"
[ -z "$word" ] && exit 0

res="$(sdcv -n "$word" 2>/dev/null | head -n 40)"
if [ -n "$res" ]; then
    printf '%s\n' "$res" | rofi -dmenu -p "$word" -l 12 >/dev/null || true
else
    notify-send "dict" "no definition for $word"
fi
