#!/bin/bash
set -euo pipefail

mkdir -p "$HOME/Scratch"
file="$HOME/Scratch/$(date +%Y.%m.%d-%H.%M).md"
touch "$file"

if command -v zed >/dev/null 2>&1; then
    zed "$file" &
else
    alacritty -e "${EDITOR:-nano}" "$file" &
fi
