#!/usr/bin/env bash
[[ "$OSTYPE" == darwin* ]] && { echo "paste.sh: not supported on macOS" >&2; exit 1; }
# Paste from clipboard into the focused window, handling terminals correctly.
TERMINALS="Alacritty|kitty|ghostty|foot|floating-tui-"
active_class=$(hyprctl activewindow -j | jq -r '.class')

if [[ "$active_class" =~ ($TERMINALS) ]]; then
    wtype -M ctrl -M shift -k v -m shift -m ctrl
else
    wtype -M shift -k Insert -m shift
fi
