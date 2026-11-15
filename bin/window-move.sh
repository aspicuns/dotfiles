#!/bin/bash
set -euo pipefail

dir="${1:-right}"

python3 - "$dir" <<'PY'
import json
import subprocess
import sys

dir_arg = sys.argv[1]
if dir_arg not in ("left", "right", "up", "down"):
    sys.exit(1)

def hypr_json(cmd):
    return json.loads(subprocess.check_output(["hyprctl", cmd, "-j"], text=True))

def hypr_eval(lua_expr):
    subprocess.run(["hyprctl", "eval", lua_expr], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

aw = hypr_json("activewindow")
if not aw or not aw.get("address"):
    sys.exit(0)

if aw.get("floating"):
    hypr_eval(f"hl.dispatch(hl.dsp.window.move({{ direction = '{dir_arg}' }}))")
    sys.exit(0)

ws_id = aw.get("workspace", {}).get("id")
clients = [
    c for c in hypr_json("clients")
    if c.get("mapped") and not c.get("floating") and c.get("workspace", {}).get("id") == ws_id
]

if len(clients) < 2:
    sys.exit(0)

def rect(c):
    x, y = c["at"]
    w, h = c["size"]
    return x, y, w, h, x + w / 2.0, y + h / 2.0

ax, ay, aw_w, ah, acx, acy = rect(aw)
addr = aw["address"]
has_neighbor = False
for c in clients:
    if c["address"] == addr:
        continue
    bx, by, bw, bh, bcx, bcy = rect(c)
    overlap_y = min(ay + ah, by + bh) > max(ay, by) + 4
    overlap_x = min(ax + aw_w, bx + bw) > max(ax, bx) + 4
    if dir_arg == "left" and overlap_y and bcx < acx - 10:
        has_neighbor = True
        break
    if dir_arg == "right" and overlap_y and bcx > acx + 10:
        has_neighbor = True
        break
    if dir_arg == "up" and overlap_x and bcy < acy - 10:
        has_neighbor = True
        break
    if dir_arg == "down" and overlap_x and bcy > acy + 10:
        has_neighbor = True
        break

if has_neighbor:
    hypr_eval(f"hl.dispatch(hl.dsp.window.swap({{ direction = '{dir_arg}' }}))")
PY
