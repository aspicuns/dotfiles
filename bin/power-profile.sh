#!/bin/bash
set -euo pipefail

mode="${1:-cycle}"
current="$(powerprofilesctl get 2>/dev/null || echo power-saver)"

if [ "$mode" = "cycle" ]; then
    case "$current" in
        power-saver) mode="performance" ;;
        *)           mode="eco" ;;
    esac
fi

case "$mode" in
    eco|power-saver)
        powerprofilesctl set power-saver
        notify-send "power" "eco (silent)"
        ;;
    performance)
        powerprofilesctl set performance
        notify-send "power" "performance (max)"
        ;;
    *)
        echo "usage: $0 [eco|performance|cycle]" >&2
        exit 1
        ;;
esac
