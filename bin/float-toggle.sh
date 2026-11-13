#!/bin/bash
set -euo pipefail

was_floating="$(hyprctl activewindow -j | grep -o '"floating":[[:space:]]*\(true\|false\)' | head -n1 | awk -F: '{gsub(/[[:space:]]/, "", $2); print $2}')"

hyprctl eval "hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))" >/dev/null

if [ "$was_floating" = "false" ]; then
    hyprctl eval "hl.dispatch(hl.dsp.window.resize_active({ exact = true, x = '70%', y = '70%' }))" >/dev/null 2>&1 || true
    hyprctl eval "hl.dispatch(hl.dsp.window.center())" >/dev/null 2>&1 || true
fi
