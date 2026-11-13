#!/bin/bash
set -euo pipefail

was_floating="$(hyprctl activewindow -j | grep -o '"floating":[[:space:]]*\(true\|false\)' | head -n1 | awk -F: '{gsub(/[[:space:]]/, "", $2); print $2}')"

hyprctl dispatch togglefloating >/dev/null

if [ "$was_floating" = "false" ]; then
    hyprctl dispatch resizeactive exact 70% 70% >/dev/null
    hyprctl dispatch centerwindow >/dev/null
fi
