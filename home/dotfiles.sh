# dotfiles: temporarily make a Home Manager-managed (read-only) config file
# editable, then save it into the repo or revert it.
#
#   dotfiles edit <file>     swap the read-only link for a writable copy
#   dotfiles save <file>     copy the edited file into the repo's
#                            home/drafts/, then restore the managed version
#   dotfiles revert <file>   throw the edits away, restore the managed version
#   dotfiles status          list files currently unlocked
#
# Files linked live from home/config are always editable and don't need this:
# git tracks them directly.
#
# (Packaged by home/scripts.nix with writeShellApplication, which adds
# `set -euo pipefail` and checks this script with shellcheck.)

repo="${NIXCONFIG:-$HOME/.local/share/nixconfig}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
mkdir -p "$state"

usage() {
  cat >&2 <<'EOF2'
usage: dotfiles edit <file>     make a managed file editable
       dotfiles save <file>     copy it to the repo's home/drafts/, restore the managed version
       dotfiles revert <file>   throw the edits away, restore the managed version
       dotfiles status          list files currently unlocked
EOF2
  exit 1
}

# The state file remembering a file's original link target.
key() { echo "$state/$(realpath -s "$1" | sed 's|/|%|g')"; }

restore() {
  local file="$1" k
  k="$(key "$file")"
  [ -f "$k" ] || { echo "not unlocked: $file" >&2; exit 1; }
  rm -f "$file"
  ln -s "$(cat "$k")" "$file"
  rm -f "$k"
}

cmd="${1:-}"
case "$cmd" in
  edit)
    file="${2:-}"; [ -n "$file" ] || usage
    k="$(key "$file")"
    [ -f "$k" ] && { echo "already unlocked: $file"; exit 0; }
    # Home Manager links always go through /nix/store, even live ones, so
    # look at where the link finally ends up (realpath), not its first hop.
    target="$(readlink "$file" || true)"
    real="$(realpath "$file")"
    if [ -z "$target" ] || [[ "$real" != /nix/store/* ]]; then
      echo "$file is already editable (it is $real); edit it directly."
      exit 1
    fi
    echo "$target" > "$k"
    rm "$file"
    cp --no-preserve=mode,ownership "$(realpath "$target")" "$file"
    chmod u+w "$file"
    echo "unlocked: $file  (dotfiles save|revert $file when done)"
    ;;
  save)
    file="${2:-}"; [ -n "$file" ] || usage
    rel="$(realpath -s "$file")"
    rel="${rel#"$HOME"/}"
    draft="$repo/home/drafts/$rel"
    mkdir -p "$(dirname "$draft")"
    cp "$file" "$draft"
    restore "$file"
    echo "saved to $draft"
    echo "This file is generated from Nix options: turn the draft into options"
    echo "in home/*.nix (or make it a plain file in home/config), then rebuild."
    ;;
  revert)
    file="${2:-}"; [ -n "$file" ] || usage
    restore "$file"
    echo "reverted: $file"
    ;;
  status)
    found=0
    for k in "$state"/*; do
      [ -e "$k" ] || continue
      found=1
      basename "$k" | sed 's|%|/|g'
    done
    [ "$found" = 1 ] || echo "nothing unlocked"
    ;;
  *) usage ;;
esac
