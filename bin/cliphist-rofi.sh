#!/bin/bash
set -euo pipefail

PIN_DIR="$HOME/.local/share/cliphist-pins"
THUMB_DIR="${XDG_RUNTIME_DIR:-/tmp}/cliphist-thumbs"
MAP_FILE="${XDG_RUNTIME_DIR:-/tmp}/cliphist-rofi.map"
mkdir -p "$PIN_DIR" "$THUMB_DIR"

build_menu() {
    : > "$MAP_FILE"
    local f name preview icon_path ts

    # Pinned items first
    for f in "$PIN_DIR"/*.item; do
        [ -e "$f" ] || continue
        name="$(basename "$f" .item)"
        preview="$(head -n1 "$PIN_DIR/$name.label" 2>/dev/null || echo "pinned")"
        icon_path="$PIN_DIR/$name.png"
        printf 'pin:%s\n' "$name" >> "$MAP_FILE"
        if [ -f "$icon_path" ]; then
            printf '[pin] %s\0icon\x1f%s\n' "$preview" "$icon_path"
        else
            printf '[pin] %s\n' "$preview"
        fi
    done

    # Recent cliphist items
    cliphist list | while IFS= read -r line; do
        local id rest thumb
        id="${line%%$'\t'*}"
        rest="${line#*$'\t'}"
        if [[ "$rest" == *"[[ binary data"* ]]; then
            thumb="$THUMB_DIR/$id.png"
            [ -f "$thumb" ] || cliphist decode "$id" > "$thumb" 2>/dev/null || true
            ts="$(date -r "$thumb" "+%d.%m.%Y %H:%M:%S" 2>/dev/null || date "+%d.%m.%Y %H:%M:%S")"
            printf 'clip:%s:%s\n' "$id" "img:$ts" >> "$MAP_FILE"
            printf 'img  %s\0icon\x1f%s\n' "$ts" "$thumb"
        else
            printf 'clip:%s:text\n' "$id" >> "$MAP_FILE"
            printf '%s\n' "$rest"
        fi
    done
}

while true; do
    set +e
    idx="$(build_menu | rofi -dmenu -i -show-icons -format i -p "clip" \
        -mesg "enter: kopyala  |  alt+p: pinle / kaldir" \
        -kb-custom-1 "Alt+p")"
    rc=$?
    set -e

    [ "$rc" -eq 1 ] && exit 0
    [ -z "$idx" ] && exit 0

    entry="$(sed -n "$((idx + 1))p" "$MAP_FILE")"
    [ -z "$entry" ] && exit 0

    if [ "$rc" -eq 0 ]; then
        if [[ "$entry" == pin:* ]]; then
            pname="${entry#pin:}"
            wl-copy < "$PIN_DIR/$pname.item"
        else
            cid="${entry#clip:}"
            cid="${cid%%:*}"
            cliphist decode "$cid" | wl-copy
        fi
        exit 0
    elif [ "$rc" -eq 10 ]; then
        if [[ "$entry" == pin:* ]]; then
            pname="${entry#pin:}"
            rm -f "$PIN_DIR/$pname.item" "$PIN_DIR/$pname.label" "$PIN_DIR/$pname.png"
        else
            rest="${entry#clip:}"
            cid="${rest%%:*}"
            kind="${rest#*:}"
            pname="$(date +%s%N)"
            cliphist decode "$cid" > "$PIN_DIR/$pname.item"
            if [[ "$kind" == img:* ]]; then
                cp "$PIN_DIR/$pname.item" "$PIN_DIR/$pname.png" 2>/dev/null || true
                printf 'img  %s\n' "${kind#img:}" > "$PIN_DIR/$pname.label"
            else
                cliphist decode "$cid" | tr '\n' ' ' | cut -c1-80 > "$PIN_DIR/$pname.label"
            fi
        fi
        continue
    else
        exit 0
    fi
done
