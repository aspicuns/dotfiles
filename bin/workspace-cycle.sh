#!/bin/bash
set -euo pipefail

next_addr="$(python3 - <<'PY'
import json, subprocess

ws = json.loads(subprocess.check_output(["hyprctl", "activeworkspace", "-j"]))
aw = json.loads(subprocess.check_output(["hyprctl", "activewindow", "-j"]))
clients = json.loads(subprocess.check_output(["hyprctl", "clients", "-j"]))

ws_id = ws.get("id")
cur_addr = aw.get("address")

same_ws = sorted(
    [c["address"] for c in clients if c.get("workspace", {}).get("id") == ws_id and c.get("mapped")],
)

if len(same_ws) <= 1:
    raise SystemExit(0)

if cur_addr in same_ws:
    idx = (same_ws.index(cur_addr) + 1) % len(same_ws)
else:
    idx = 0

print(same_ws[idx])
PY
)"

[ -z "$next_addr" ] && exit 0
hyprctl eval "hl.dispatch(hl.dsp.focus({ window = 'address:$next_addr' })); hl.dispatch(hl.dsp.window.alter_zorder({ mode = 'top' }))" >/dev/null
