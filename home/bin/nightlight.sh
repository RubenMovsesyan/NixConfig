#!/usr/bin/env bash
[[ "$OSTYPE" == darwin* ]] && { echo "nightlight.sh: not supported on macOS" >&2; exit 1; }
# Toggle night light via hyprsunset

ON_TEMP=4000

if pgrep -x hyprsunset > /dev/null; then
    killall hyprsunset
    notify-send "☀️ Daylight screen temperature"
else
    setsid hyprsunset -t "$ON_TEMP" &>/dev/null &
    notify-send "🌙 Nightlight screen temperature"
fi
