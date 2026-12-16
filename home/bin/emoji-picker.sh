#!/usr/bin/env bash
[[ "$OSTYPE" == darwin* ]] && { echo "emoji-picker.sh: not supported on macOS" >&2; exit 1; }
# Opens the walker emoji picker, then types the selected emoji into the focused window.
# Walker copies the emoji to clipboard; we then type it via wtype.

# Snapshot clipboard before picker opens
old_clip=$(wl-paste 2>/dev/null)

walker -m symbols

# Get what walker copied
new_clip=$(wl-paste 2>/dev/null)

# If clipboard changed, type the emoji into the focused window
if [ -n "$new_clip" ] && [ "$new_clip" != "$old_clip" ]; then
    wtype "$new_clip"
fi
