#!/usr/bin/env python3
"""Minimal evdev mouse click sound daemon using PipeWire (pw-play)."""

import glob
import os
import select
import signal
import struct
import subprocess
import sys
import time

EVENT_STRUCT = struct.Struct("llHHi")  # tv_sec, tv_usec, type, code, value
EV_KEY = 1
MOUSE_BTNS = {272, 273, 274, 275, 276}  # BTN_LEFT, RIGHT, MIDDLE, SIDE, EXTRA
MATCH_KEYWORDS = ("mouse", "g305", "touchpad")

SOUND_DIR = os.path.expanduser("~/.config/wayvibes/mouse")
DOWN_WAV = os.path.join(SOUND_DIR, "click_down.wav")
UP_WAV = os.path.join(SOUND_DIR, "click_up.wav")


def find_mouse_fds() -> dict[int, str]:
    fds: dict[int, str] = {}
    for name_path in sorted(glob.glob("/sys/class/input/event*/device/name")):
        try:
            with open(name_path, "r", encoding="utf-8", errors="ignore") as f:
                dev_name = f.read().strip()
        except OSError:
            continue
        low = dev_name.lower()
        if not any(k in low for k in MATCH_KEYWORDS):
            continue
        event_node = name_path.split("/")[4]
        dev_path = f"/dev/input/{event_node}"
        try:
            fd = os.open(dev_path, os.O_RDONLY | os.O_NONBLOCK)
            fds[fd] = dev_name
        except OSError:
            continue
    return fds


def play_sound(path: str, volume: str) -> None:
    if not os.path.exists(path):
        return
    subprocess.Popen(
        ["pw-play", "--volume", volume, path],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main() -> int:
    signal.signal(signal.SIGCHLD, signal.SIG_IGN)
    running = True

    def handle_stop(_signum: int, _frame: object) -> None:
        nonlocal running
        running = False

    signal.signal(signal.SIGTERM, handle_stop)
    signal.signal(signal.SIGINT, handle_stop)

    fds = find_mouse_fds()
    if not fds:
        time.sleep(1.0)
        fds = find_mouse_fds()
    if not fds:
        return 1

    try:
        while running:
            readable, _, _ = select.select(list(fds.keys()), [], [], 1.0)
            for fd in readable:
                try:
                    data = os.read(fd, EVENT_STRUCT.size * 16)
                except BlockingIOError:
                    continue
                except OSError:
                    os.close(fd)
                    fds.pop(fd, None)
                    continue
                for offset in range(0, len(data) - (len(data) % EVENT_STRUCT.size), EVENT_STRUCT.size):
                    _, _, ev_type, code, value = EVENT_STRUCT.unpack_from(data, offset)
                    if ev_type == EV_KEY and code in MOUSE_BTNS:
                        if value == 1:
                            play_sound(DOWN_WAV, "0.9")
                        elif value == 0:
                            play_sound(UP_WAV, "0.7")
    finally:
        for fd in fds:
            try:
                os.close(fd)
            except OSError:
                pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
