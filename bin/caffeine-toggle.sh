#!/bin/bash
set -euo pipefail

if pgrep -x hypridle >/dev/null 2>&1; then
    pkill -x hypridle
    notify-send "caffeine" "ON (ekran kapanmaz)"
else
    hypridle >/dev/null 2>&1 &
    disown
    notify-send "caffeine" "OFF (normal uyku)"
fi
