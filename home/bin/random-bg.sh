#!/bin/bash
# Pick a random background from a directory and set it
# Usage: random-bg.sh [directory]
#   If no directory given, uses the current theme's backgrounds/

THEMES_DIR="$HOME/.local/share/dotfiles/themes"
STATE_FILE="$HOME/.local/share/dotfiles/current_theme"

if [ -n "$1" ]; then
    bg_dir="$1"
else
    [ -f "$STATE_FILE" ] || { echo "No theme set" >&2; exit 1; }
    bg_dir="$THEMES_DIR/$(cat "$STATE_FILE")/backgrounds"
fi

[ -d "$bg_dir" ] || { echo "Background dir not found: $bg_dir" >&2; exit 1; }

# Collect image files
shopt -s nullglob
images=("$bg_dir"/*.{png,jpg,jpeg,webp,bmp})
shopt -u nullglob

[ ${#images[@]} -eq 0 ] && { echo "No images found in $bg_dir" >&2; exit 1; }

# Pick one at random
chosen="${images[RANDOM % ${#images[@]}]}"

if [[ "$OSTYPE" == darwin* ]]; then
    osascript -e "tell application \"Finder\" to set desktop picture to POSIX file \"$chosen\""
else
    # wallpaper daemon: awww on Arch, swww on Ubuntu (compatible CLI)
    command -v awww >/dev/null 2>&1 && wallpaper_cmd=awww || wallpaper_cmd=swww
    "$wallpaper_cmd" img "$chosen" --transition-type fade --transition-duration 1
fi
