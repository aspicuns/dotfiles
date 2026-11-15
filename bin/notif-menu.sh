#!/usr/bin/env bash
set -euo pipefail

is_dnd=0
if makoctl mode 2>/dev/null | grep -qx "do-not-disturb"; then
    is_dnd=1
fi

dnd_label="DND: Off  ->  Turn On"
if [ "$is_dnd" -eq 1 ]; then
    dnd_label="DND: On   ->  Turn Off"
fi

menu_lines="$(python3 -c '
import subprocess, sys
dnd_label = sys.argv[1]
print(dnd_label)
try:
    out = subprocess.check_output(["makoctl", "history"], text=True, stderr=subprocess.DEVNULL)
except Exception:
    sys.exit(0)
cur_summary = None
cur_app = None
items = []
for raw in out.splitlines():
    if raw.startswith("Notification "):
        if cur_summary is not None:
            items.append(f"[{cur_app or \"notify\"}] {cur_summary}")
        cur_summary = raw.split(": ", 1)[1].strip() if ": " in raw else ""
        cur_app = ""
    elif raw.startswith("  App name: "):
        cur_app = raw.split(": ", 1)[1].strip()
if cur_summary is not None:
    items.append(f"[{cur_app or \"notify\"}] {cur_summary}")
for item in items[:20]:
    print(item)
' "$dnd_label")"

set +e
idx="$(printf '%s\n' "$menu_lines" | rofi -dmenu -i -format i -p "notif")"
rc=$?
set -e

[ "$rc" -ne 0 ] && exit 0
[ -z "$idx" ] && exit 0

if [ "$idx" -eq 0 ]; then
    makoctl mode -t do-not-disturb >/dev/null
    quickshell ipc call dnd sync >/dev/null 2>&1 || true
fi
