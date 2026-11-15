#!/usr/bin/env python3
"""Event-driven evdev watcher emitting CapsLock/NumLock state changes on stdout."""

import ctypes
import fcntl
import glob
import json
import os
import select
import signal
import struct
import subprocess
import sys
import time

PR_SET_PDEATHSIG = 1

EVENT_STRUCT = struct.Struct("llHHi")
EV_KEY = 0x01
EV_LED = 0x11
KEY_CAPSLOCK = 58
KEY_NUMLOCK = 69
LED_NUML = 0x00
LED_CAPSL = 0x01
EVIOCGLED_4 = (2 << 30) | (4 << 16) | (ord("E") << 8) | 0x19

RESCAN_INTERVAL = 3.0
KEY_FALLBACK_DELAY = 0.045
DEDUP_WINDOW = 0.15


def read_led_state(fd: int) -> dict[str, int]:
    buf = bytearray(4)
    fcntl.ioctl(fd, EVIOCGLED_4, buf)
    mask = int.from_bytes(buf, "little")
    return {
        "num": int(bool(mask & (1 << LED_NUML))),
        "caps": int(bool(mask & (1 << LED_CAPSL))),
    }


def read_hyprctl_state(kind: str) -> int | None:
    try:
        out = subprocess.check_output(["hyprctl", "devices", "-j"], text=True, timeout=1.0)
        key = "capsLock" if kind == "caps" else "numLock"
        kbs = json.loads(out).get("keyboards", [])
        for kb in kbs:
            if kb.get("main"):
                return int(bool(kb.get(key)))
        if kbs:
            return int(bool(kbs[0].get(key)))
    except Exception:
        pass
    return None


def supports_lock_keys(key_caps_hex: str) -> bool:
    words = [int(w, 16) for w in key_caps_hex.split()]
    words.reverse()
    for code in (KEY_CAPSLOCK, KEY_NUMLOCK):
        idx, bit = code // 64, code % 64
        if idx < len(words) and ((words[idx] >> bit) & 1):
            return True
    return False


def scan_devices(open_devs: dict[str, dict]) -> None:
    present: set[str] = set()
    for cap_path in sorted(glob.glob("/sys/class/input/event*/device/capabilities/key")):
        ev_node = cap_path.split("/")[4]
        dev_path = f"/dev/input/{ev_node}"
        try:
            with open(cap_path, "r", encoding="utf-8") as f:
                if not supports_lock_keys(f.read()):
                    continue
            with open(f"/sys/class/input/{ev_node}/device/capabilities/led", "r", encoding="utf-8") as f:
                has_led = int(f.read().strip() or "0", 16) != 0
        except OSError:
            continue

        present.add(dev_path)
        if dev_path in open_devs:
            continue

        try:
            fd = os.open(dev_path, os.O_RDONLY | os.O_NONBLOCK)
            led_state = read_led_state(fd) if has_led else {}
        except OSError:
            continue

        open_devs[dev_path] = {
            "fd": fd,
            "path": dev_path,
            "has_led": has_led,
            "led_state": led_state,
        }

    for stale in [p for p in open_devs if p not in present]:
        try:
            os.close(open_devs[stale]["fd"])
        except OSError:
            pass
        del open_devs[stale]


def main() -> None:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
    ppid = os.getppid()
    try:
        ctypes.CDLL("libc.so.6").prctl(PR_SET_PDEATHSIG, signal.SIGTERM, 0, 0, 0)
    except OSError:
        pass
    if os.getppid() != ppid:
        sys.exit(0)

    open_devs: dict[str, dict] = {}
    scan_devices(open_devs)
    last_scan = time.monotonic()
    last_emit: dict[str, tuple[int, float]] = {}
    # kind -> (deadline, dev_info)
    pending: dict[str, tuple[float, dict]] = {}

    def emit(kind: str, val: int) -> None:
        now = time.monotonic()
        prev = last_emit.get(kind)
        if prev and prev[0] == val and (now - prev[1]) < DEDUP_WINDOW:
            return
        last_emit[kind] = (val, now)
        pending.pop(kind, None)
        sys.stdout.write(f"{kind} {val}\n")
        sys.stdout.flush()

    try:
        while True:
            fd_map = {info["fd"]: info for info in open_devs.values()}
            now = time.monotonic()
            timeout = max(0.2, RESCAN_INTERVAL - (now - last_scan))
            for deadline, _ in pending.values():
                timeout = min(timeout, max(0.005, deadline - now))

            readable, _, _ = select.select(list(fd_map.keys()), [], [], timeout) if fd_map else ([], [], [])
            if not fd_map:
                time.sleep(timeout)

            now = time.monotonic()
            for fd in readable:
                info = fd_map.get(fd)
                if not info:
                    continue
                try:
                    data = os.read(fd, EVENT_STRUCT.size * 64)
                except BlockingIOError:
                    continue
                except OSError:
                    try:
                        os.close(fd)
                    except OSError:
                        pass
                    open_devs.pop(info["path"], None)
                    continue

                for i in range(0, len(data) - (len(data) % EVENT_STRUCT.size), EVENT_STRUCT.size):
                    _, _, ev_type, code, value = EVENT_STRUCT.unpack_from(data, i)
                    if ev_type == EV_LED and info["has_led"]:
                        kind = "caps" if code == LED_CAPSL else ("num" if code == LED_NUML else None)
                        if kind and info["led_state"].get(kind) != value:
                            info["led_state"][kind] = value
                            emit(kind, int(bool(value)))
                    elif ev_type == EV_KEY and value == 1:
                        kind = "caps" if code == KEY_CAPSLOCK else ("num" if code == KEY_NUMLOCK else None)
                        if kind:
                            pending[kind] = (now + KEY_FALLBACK_DELAY, info)

            now = time.monotonic()
            for kind, (deadline, info) in list(pending.items()):
                if now < deadline:
                    continue
                pending.pop(kind, None)
                val = None
                if info["has_led"]:
                    try:
                        state = read_led_state(info["fd"])
                        info["led_state"] = state
                        val = state[kind]
                    except OSError:
                        pass
                if val is None:
                    val = read_hyprctl_state(kind)
                if val is not None:
                    emit(kind, val)

            if (now - last_scan) >= RESCAN_INTERVAL:
                scan_devices(open_devs)
                last_scan = now
    finally:
        for info in open_devs.values():
            try:
                os.close(info["fd"])
            except OSError:
                pass


if __name__ == "__main__":
    main()
