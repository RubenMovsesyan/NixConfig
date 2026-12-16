#!/usr/bin/env bash
[[ "$OSTYPE" == darwin* ]] && { echo "clipboard.sh: not supported on macOS" >&2; exit 1; }
# Universal clipboard — detects terminals and sends CTRL+SHIFT instead of CTRL
TERMINALS="Alacritty|kitty|ghostty|foot"
active_class=$(hyprctl activewindow -j | jq -r '.class')

case "$1" in
    copy)
        if [[ "$active_class" =~ ^($TERMINALS)$ ]]; then
            wtype -M ctrl -M shift -k c -m shift -m ctrl
        else
            wtype -M ctrl -k c -m ctrl
        fi
        ;;
    paste)
        if [[ "$active_class" =~ ^($TERMINALS)$ ]]; then
            wtype -M ctrl -M shift -k v -m shift -m ctrl
        else
            wtype -M ctrl -k v -m ctrl
        fi
        ;;
    cut)
        wtype -M ctrl -k x -m ctrl
        ;;
esac
