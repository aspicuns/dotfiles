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
            window { width: 840px; }
            listview { columns: 2; lines: 5; spacing: 8px; }
            element { padding: 8px 10px; spacing: 12px; }
            element-icon { size: 64px; }
        '
)"

[ -z "$choice" ] && exit 0
awww img "$WALL_DIR/$choice" --transition-type fade --transition-duration 0.6
