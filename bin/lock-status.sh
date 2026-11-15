#!/bin/bash
set -euo pipefail

# Wi-Fi status
wifi_state="$(nmcli -t -f WIFI g 2>/dev/null | head -n1 || echo "disabled")"
if [ "$wifi_state" = "enabled" ]; then
    ssid="$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1=="yes"{print $2; exit}')"
    if [ -n "$ssid" ]; then
        wifi="󰤨 $ssid"
    else
        wifi="󰤩 --"
    fi
else
    wifi="󰤮 off"
fi

# Bluetooth status
if bluetoothctl show 2>/dev/null | grep -q "Powered: yes"; then
    bt_dev="$(bluetoothctl devices Connected 2>/dev/null | grep '^Device ' | head -n1 | cut -d' ' -f3-)"
    if [ -n "$bt_dev" ]; then
        bt="󰂱 $bt_dev"
    else
        bt="󰂯 on"
    fi
else
    bt="󰂲 off"
fi

# Battery status
cap="$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 || echo "?")"
stat="$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n1 || echo "")"
if [ "$stat" = "Charging" ]; then
    bat="󰂄 ${cap}%"
elif [ "$stat" = "Full" ]; then
    bat="󰁹 ${cap}%"
else
    bat="󰁹 ${cap}%"
fi

printf "%s   %s   %s\n" "$wifi" "$bt" "$bat"
