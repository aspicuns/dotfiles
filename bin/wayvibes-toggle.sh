#!/bin/bash
set -euo pipefail

if pgrep -x wayvibes >/dev/null 2>&1; then
    pkill -x wayvibes
    notify-send "wayvibes" "off"
    exit 0
fi

PACK_DIR="$HOME/.config/wayvibes/soundpack"
if [ ! -d "$PACK_DIR" ]; then
    PACK_DIR="$(find /usr/share/wayvibes /usr/local/share/wayvibes "$HOME/.local/share/wayvibes" -maxdepth 2 -name config.json -printf '%h\n' 2>/dev/null | head -n1 || true)"
fi

if [ -n "$PACK_DIR" ] && [ -d "$PACK_DIR" ]; then
    wayvibes "$PACK_DIR" >/dev/null 2>&1 &
else
    wayvibes >/dev/null 2>&1 &
fi
disown
notify-send "wayvibes" "on"
