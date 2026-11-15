#!/bin/bash
set -euo pipefail

if pgrep -x wayvibes >/dev/null 2>&1; then
    pkill -x wayvibes
    notify-send "wayvibes" "off"
    exit 0
fi

PACK_DIR="$HOME/.config/wayvibes/soundpack"
if [ ! -f "$PACK_DIR/config.json" ]; then
    PACK_DIR="$(find /usr/share/wayvibes /usr/local/share/wayvibes "$HOME/.local/share/wayvibes" -maxdepth 2 -name config.json -printf '%h\n' 2>/dev/null | head -n1 || true)"
fi

if [ -z "$PACK_DIR" ] || [ ! -f "$PACK_DIR/config.json" ]; then
    notify-send -u critical "wayvibes" "soundpack bulunamadı (~/.config/wayvibes/soundpack)"
    exit 1
fi

wayvibes "$PACK_DIR" --device-name "AT Translated Set 2 keyboard" -v 1.5 >/dev/null 2>&1 &
disown
sleep 0.2

if pgrep -x wayvibes >/dev/null 2>&1; then
    notify-send "wayvibes" "on"
else
    notify-send -u critical "wayvibes" "başlatılamadı"
    exit 1
fi
