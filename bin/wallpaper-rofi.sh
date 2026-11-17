#!/bin/bash
set -euo pipefail

WALL_DIR="$HOME/Pictures/Wallpapers"
mkdir -p "$WALL_DIR"

shopt -s nullglob
files=("$WALL_DIR"/*.{png,jpg,jpeg,webp})
[ "${#files[@]}" -eq 0 ] && notify-send "wallpaper" "no images in ~/Pictures/Wallpapers" && exit 0

choice="$(
    for f in "${files[@]}"; do
        printf '%s\0icon\x1f%s\n' "$(basename "$f")" "$f"
    done | rofi -dmenu -i -show-icons -p "wall" \
        -theme-str '
            window { width: 720px; }
            listview { columns: 2; lines: 2; spacing: 12px; flow: horizontal; }
            element { padding: 8px; border-radius: 10px; children: [ element-icon ]; }
            element selected.normal, element selected.active { border: 2px; border-color: @accent; }
            element-icon { size: 320px; horizontal-align: 0.5; vertical-align: 0.5; }
            element-text { enabled: false; }
        '
)"

[ -z "$choice" ] && exit 0
awww img "$WALL_DIR/$choice" --transition-type fade --transition-duration 0.6
