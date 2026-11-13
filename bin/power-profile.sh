#!/bin/bash
set -euo pipefail

# Power + refresh rate switcher for Monster eDP-1
mode="${1:-cycle}"
current="$(powerprofilesctl get 2>/dev/null || echo balanced)"

if [ "$mode" = "cycle" ]; then
    case "$current" in
        power-saver) mode="balanced" ;;
        balanced)    mode="performance" ;;
        *)           mode="eco" ;;
    esac
fi

case "$mode" in
    eco|power-saver)
        powerprofilesctl set power-saver
        hyprctl eval "hl.monitor({ output = 'eDP-1', mode = '1920x1080@60', position = '0x0', scale = 1 })" >/dev/null
        notify-send "power" "eco (60Hz / silent)"
        ;;
    balanced)
        powerprofilesctl set balanced
        hyprctl eval "hl.monitor({ output = 'eDP-1', mode = '1920x1080@144', position = '0x0', scale = 1 })" >/dev/null
        notify-send "power" "balanced (144Hz / intel)"
        ;;
    performance)
        powerprofilesctl set performance
        hyprctl eval "hl.monitor({ output = 'eDP-1', mode = '1920x1080@144', position = '0x0', scale = 1 })" >/dev/null
        notify-send "power" "performance (144Hz / max)"
        ;;
    *)
        echo "usage: $0 [eco|balanced|performance|cycle]" >&2
        exit 1
        ;;
esac
