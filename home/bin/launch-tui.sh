#!/usr/bin/env bash
# Launch a TUI app in a floating terminal window (foot), or focus it if already open.
# Usage: launch-tui.sh <command> [args...]
# The window's class is floating-tui-<command>, matched by a rule in
# ~/.config/hypr/windows.lua.

cmd="$1"
shift
app_class="floating-tui-$(basename "$cmd")"

existing=$(hyprctl clients -j | jq -r --arg c "$app_class" \
  '.[] | select(.class == $c) | .address' | head -n1)

if [ -n "$existing" ]; then
    hyprctl dispatch focuswindow "address:$existing"
else
    term-exec --class "$app_class" -e "$cmd" "$@"
fi
