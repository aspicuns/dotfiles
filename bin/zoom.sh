#!/bin/bash
set -euo pipefail

dir="${1:-in}"
cur="$(hyprctl getoption cursor:zoom_factor -j | grep -oE '"float":[[:space:]]*[0-9]+(\.[0-9]+)?' | grep -oE '[0-9]+(\.[0-9]+)?' | head -n1)"
cur="${cur:-1.0}"

if [ "$dir" = "in" ]; then
    next="$(awk -v z="$cur" 'BEGIN{v=z+0.50; if(v>4.0) v=4.0; printf "%.2f", v}')"
else
    next="$(awk -v z="$cur" 'BEGIN{v=z-0.50; if(v<1.0) v=1.0; printf "%.2f", v}')"
fi

hyprctl eval "hl.config({ cursor = { zoom_factor = $next } })" >/dev/null
