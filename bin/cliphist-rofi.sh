#!/bin/bash
set -euo pipefail

PIN_DIR="$HOME/.local/share/cliphist-pins"
THUMB_DIR="${XDG_RUNTIME_DIR:-/tmp}/cliphist-thumbs"
mkdir -p "$PIN_DIR" "$THUMB_DIR"

# Build rofi input stream: pinned items first, then recent cliphist items
build_menu() {
    local f name preview icon_path
    for f in "$PIN_DIR"/*.item; do
        [ -e "$f" ] || continue
        name="$(basename "$f" .item)"
        preview="$(head -n1 "$PIN_DIR/$name.label" 2>/dev/null || echo "pinned item")"
        icon_path="$PIN_DIR/$name.png"
        if [ -f "$icon_path" ]; then
            printf 'pin:%s\t%s\0icon\x1f%s\n' "$name" "$preview" "$icon_path"
        else
            printf 'pin:%s\t%s\n' "$name" "$preview"
        fi
    done

    cliphist list | while IFS= read -r line; do
        local id rest thumb
        id="${line%%$'\t'*}"
        rest="${line#*$'\t'}"
        if [[ "$rest" =~ \[\[\ binary\ data.*\ (png|jpg|jpeg|webp|bmp) ]]; then
            thumb="$THUMB_DIR/$id.png"
            [ -f "$thumb" ] || cliphist decode "$id" > "$thumb" 2>/dev/null || true
            printf '%s\t%s\0icon\x1f%s\n' "$id" "$rest" "$thumb"
        else
            printf '%s\t%s\n' "$id" "$rest"
        fi
    done
}

while true; do
    set +e
    choice="$(build_menu | rofi -dmenu -i -show-icons -p "clip" \
        -mesg "enter: kopyala  |  alt+p: pinle / kaldir" \
        -kb-custom-1 "Alt+p")"
    rc=$?
    set -e

    # Esc / cancel
    [ "$rc" -eq 1 ] && exit 0
    [ -z "$choice" ] && exit 0

    key="${choice%%$'\t'*}"
    label="${choice#*$'\t'}"

    if [ "$rc" -eq 0 ]; then
        if [[ "$key" == pin:* ]]; then
            pname="${key#pin:}"
            wl-copy < "$PIN_DIR/$pname.item"
        else
            cliphist decode "$key" | wl-copy
        fi
        exit 0
    elif [ "$rc" -eq 10 ]; then
        if [[ "$key" == pin:* ]]; then
            pname="${key#pin:}"
            rm -f "$PIN_DIR/$pname.item" "$PIN_DIR/$pname.label" "$PIN_DIR/$pname.png"
        else
            pname="$(date +%s%N)"
            cliphist decode "$key" > "$PIN_DIR/$pname.item"
            if [[ "$label" =~ \[\[\ binary\ data.*\ (png|jpg|jpeg|webp|bmp) ]]; then
                cp "$PIN_DIR/$pname.item" "$PIN_DIR/$pname.png" 2>/dev/null || true
                printf '[image] %s\n' "$label" > "$PIN_DIR/$pname.label"
            else
                printf '%s\n' "$label" | tr '\n' ' ' | cut -c1-80 > "$PIN_DIR/$pname.label"
            fi
        fi
        continue
    else
        exit 0
    fi
done
