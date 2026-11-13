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
        hyprctl keyword monitor "eDP-1,1920x1080@60,0x0,1" >/dev/null
        notify-send "power" "eco (60Hz / silent)"
        ;;
    balanced)
        powerprofilesctl set balanced
        hyprctl keyword monitor "eDP-1,1920x1080@144,0x0,1" >/dev/null
        notify-send "power" "balanced (144Hz / intel)"
        ;;
    performance)
        powerprofilesctl set performance
        hyprctl keyword monitor "eDP-1,1920x1080@144,0x0,1" >/dev/null
        notify-send "power" "performance (144Hz / max)"
        ;;
    *)
        echo "usage: $0 [eco|balanced|performance|cycle]" >&2
        exit 1
        ;;
esac
