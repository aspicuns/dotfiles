#!/bin/bash
set -euo pipefail

if pgrep -f "gpu-screen-recorder" >/dev/null 2>&1; then
    pkill -SIGINT -f "gpu-screen-recorder"
    notify-send "rec" "saved to ~/Videos"
else
    mkdir -p "$HOME/Videos"
    out="$HOME/Videos/rec_$(date +%Y-%m-%d_%H-%M-%S).mp4"
    gpu-screen-recorder -w screen -f 60 -a default_output -o "$out" >/dev/null 2>&1 &
    disown
    notify-send "rec" "started"
fi
