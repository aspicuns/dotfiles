#!/bin/bash
set -euo pipefail

mkdir -p "$HOME/Scratch"
file="$HOME/Scratch/$(date +%Y.%m.%d-%H.%M).md"
touch "$file"

if command -v zeditor >/dev/null 2>&1; then
    zeditor "$file" >/dev/null 2>&1 &
elif command -v zed >/dev/null 2>&1; then
    zed "$file" >/dev/null 2>&1 &
else
    alacritty -e "${EDITOR:-nano}" "$file" &
fi
