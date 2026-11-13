#!/bin/bash
set -euo pipefail

mode="${1:-next}"

lua_cmd="$(python3 - "$mode" <<'PY'
import json, subprocess, sys

mode = sys.argv[1]
ws = json.loads(subprocess.check_output(["hyprctl", "activeworkspace", "-j"]))
clients = json.loads(subprocess.check_output(["hyprctl", "clients", "-j"]))

a = ws.get("id", 1)
if a < 1:
    raise SystemExit(0)

if mode == "prev":
    if a <= 1:
        raise SystemExit(0)
    b = a - 1
elif mode == "next":
    if a >= 10:
        raise SystemExit(0)
    b = a + 1
else:
    raise SystemExit(1)

addrs_a = [c["address"] for c in clients if c.get("workspace", {}).get("id") == a and c.get("mapped")]
addrs_b = [c["address"] for c in clients if c.get("workspace", {}).get("id") == b and c.get("mapped")]

stmts = []
for addr in addrs_a:
    stmts.append(f"hl.dispatch(hl.dsp.window.move({{ workspace = {b}, window = 'address:{addr}', silent = true }}))")
for addr in addrs_b:
    stmts.append(f"hl.dispatch(hl.dsp.window.move({{ workspace = {a}, window = 'address:{addr}', silent = true }}))")

stmts.append(f"hl.dispatch(hl.dsp.focus({{ workspace = {b} }}))")
print("; ".join(stmts))
PY
)"

[ -z "$lua_cmd" ] && exit 0
hyprctl eval "$lua_cmd" >/dev/null
