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

apply_cpu_limit() {
    if [ -x /usr/local/bin/cpu-power-limit ]; then
        sudo -n /usr/local/bin/cpu-power-limit "$1" >/dev/null 2>&1 || true
    fi
}

case "$mode" in
    eco|power-saver)
        powerprofilesctl set power-saver
        apply_cpu_limit eco
        [ "${POWER_QUIET:-0}" = "1" ] || notify-send -h string:x-canonical-private-synchronous:power "power" "eco (silent)"
        ;;
    performance)
        powerprofilesctl set performance
        apply_cpu_limit performance
        [ "${POWER_QUIET:-0}" = "1" ] || notify-send -h string:x-canonical-private-synchronous:power "power" "performance (max)"
        ;;
    *)
        echo "usage: $0 [eco|performance|cycle]" >&2
        exit 1
        ;;
esac
