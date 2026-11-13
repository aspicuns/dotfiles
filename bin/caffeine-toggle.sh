#!/bin/bash
set -euo pipefail

if pgrep -x hypridle >/dev/null 2>&1; then
    pkill -x hypridle
    notify-send "caffeine" "enabled (idle off)"
else
    hypridle >/dev/null 2>&1 &
    disown
    notify-send "caffeine" "disabled (idle on)"
fi
