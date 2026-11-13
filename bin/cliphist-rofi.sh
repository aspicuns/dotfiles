#!/bin/bash
set -euo pipefail

selection="$(cliphist list | rofi -dmenu -p "clip")"
[ -n "$selection" ] && printf '%s\n' "$selection" | cliphist decode | wl-copy
