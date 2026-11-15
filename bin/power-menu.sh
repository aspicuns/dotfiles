#!/usr/bin/env bash
set -euo pipefail

choice=$(printf "󰌾  Lock\n󰤄  Suspend\n󰍃  Logout\n󰜉  Reboot\n󰐥  Poweroff\n" | rofi -dmenu -i -p "power" -no-custom \
    -theme-str 'window { width: 320px; } listview { lines: 5; }') || exit 0

case "$choice" in
    *Lock*|*lock*)         loginctl lock-session ;;
    *Suspend*|*suspend*)   systemctl suspend ;;
    *Logout*|*logout*)     hyprctl eval "hl.dispatch(hl.dsp.exit())" ;;
    *Reboot*|*reboot*)     systemctl reboot ;;
    *Poweroff*|*poweroff*) systemctl poweroff ;;
esac
