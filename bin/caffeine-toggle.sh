#!/bin/bash
set -euo pipefail

if pgrep -x hypridle >/dev/null 2>&1; then
    pkill -x hypridle
    notify-send "caffeine" "on"
else
    hypridle >/dev/null 2>&1 &
    disown
    notify-send "caffeine" "off"
fi
