#!/bin/bash
set -euo pipefail

if [ -z "$(ls -A "$HOME/.stardict/dic" 2>/dev/null)" ] && [ -z "$(ls -A /usr/share/stardict/dic 2>/dev/null)" ]; then
    notify-send "dict" "sozluk veritabani yok (~/.stardict/dic)"
    exit 0
fi

word="$(rofi -dmenu -p "dict" -l 0)"
[ -z "$word" ] && exit 0

res="$(sdcv -n "$word" 2>/dev/null | python3 -c '
import html, re, sys
out = []
for line in sys.stdin:
    s = line.strip()
    if not s or s.startswith("Found ") or s.startswith("Nothing similar to ") or s.startswith("-->"):
        continue
    s = re.sub(r"</?(li|div|p|br|ol|ul)[^>]*>", "\n", s)
    s = html.unescape(re.sub(r"<[^>]+>", "", s))
    for part in s.splitlines():
        part = " ".join(part.split())
        if part:
            out.append(part)
print("\n".join(out[:40]))
')"
if [ -n "$res" ]; then
    printf '%s\n' "$res" | rofi -dmenu -p "$word" -l 12 >/dev/null || true
else
    notify-send "dict" "no definition for $word"
fi
