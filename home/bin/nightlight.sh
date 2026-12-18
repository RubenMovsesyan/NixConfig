#!/usr/bin/env bash
[[ "$OSTYPE" == darwin* ]] && { echo "nightlight.sh: not supported on macOS" >&2; exit 1; }
# Toggle night light via hyprsunset

ON_TEMP=4000

if pgrep -x hyprsunset > /dev/null; then
    killall -w hyprsunset
    qs ipc call display refresh
    qs ipc call status message "󰖨" "Night light off"
else
    setsid hyprsunset -t "$ON_TEMP" &>/dev/null &
    sleep 0.2
    qs ipc call display refresh
    qs ipc call status message "󰖔" "Night light on"
fi
