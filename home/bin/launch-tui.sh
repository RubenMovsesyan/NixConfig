#!/bin/bash
[[ "$OSTYPE" == darwin* ]] && { echo "launch-tui.sh: not supported on macOS" >&2; exit 1; }
# Launch a TUI app in a floating terminal window (foot), or focus it if already open.
# Usage: launch-tui.sh <command> [args...]
# Sets --class to floating-tui-<command> for window rule matching.

cmd="$1"
shift
app_class="floating-tui-$(basename "$cmd")"

CURRENT_TERM=$(cat "$HOME/.config/switch-term" 2>/dev/null || echo foot)

# Ghostty doesn't support custom app-id, so match by title instead
if [ "$CURRENT_TERM" = "ghostty" ]; then
    existing=$(hyprctl clients -j | jq -r --arg t "$app_class" \
      '.[] | select(.title == $t) | .address' | head -n1)
else
    existing=$(hyprctl clients -j | jq -r --arg c "$app_class" \
      '.[] | select(.class == $c) | .address' | head -n1)
fi

if [ -n "$existing" ]; then
    hyprctl dispatch focuswindow "address:$existing"
else
    term-exec --class "$app_class" -e "$cmd" "$@"
fi
