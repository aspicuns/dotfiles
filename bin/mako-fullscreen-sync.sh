#!/usr/bin/env bash
set -euo pipefail

sock="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-}/.socket2.sock"

if [[ ! -S "$sock" ]]; then
    exit 1
fi

nc -U "$sock" | while IFS= read -r line; do
    case "$line" in
        fullscreen\>\>1*)
            makoctl mode -a fullscreen || true
            ;;
        fullscreen\>\>0*)
            makoctl mode -r fullscreen || true
            ;;
    esac
done
