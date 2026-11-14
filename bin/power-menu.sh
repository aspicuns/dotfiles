#!/usr/bin/env bash
set -euo pipefail

choice=$(printf "lock\nsuspend\nlogout\nreboot\npoweroff\n" | rofi -dmenu -i -p "power" -no-custom) || exit 0

case "$choice" in
    lock)     loginctl lock-session ;;
    suspend)  systemctl suspend ;;
    logout)   hyprctl eval "hl.dispatch(hl.dsp.exit())" ;;
    reboot)   systemctl reboot ;;
    poweroff) systemctl poweroff ;;
esac
