#!/usr/bin/env bash
# Restart waybar whenever a monitor is added/removed.
# Waybar (single bar config, no "output") can leave a stale duplicate bar on the
# primary display after a monitor unplug/replug; restarting recreates the bars cleanly.
# Listens on Hyprland's event socket (socket2) via nc.

[[ "$OSTYPE" == darwin* ]] && exit 0

socket="${XDG_RUNTIME_DIR}/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock"
[ -S "$socket" ] || exit 0

last=0
nc -U "$socket" 2>/dev/null | while IFS= read -r line; do
    case "$line" in
        monitoradded*|monitorremoved*)
            now=$(date +%s)
            (( now - last < 2 )) && continue   # debounce the burst of events from one hotplug
            last=$now
            pkill -x waybar 2>/dev/null
            sleep 0.5
            setsid waybar >/dev/null 2>&1 &
            ;;
    esac
done
