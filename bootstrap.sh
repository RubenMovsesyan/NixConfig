#!/usr/bin/env bash
# Switch a freshly installed NixOS machine to this configuration.
#
#   ./bootstrap.sh
#
# Run it from the repo, on the new machine, after a normal NixOS install
# (graphical installer, user `rmovs`). It asks a few questions, then:
#   1. records the machine's generated files in machines/<name>/:
#      the installer's hardware-configuration.nix (disks) and a nixos-facter
#      hardware report (drivers, NVIDIA, ...)
#   2. writes the answers to machines/<name>/settings.nix (this machine's
#      own `my.*` choices)
#   3. builds this config as the next boot (Limine, Hyprland, everything)
# Then reboot. Safe to run again: it keeps files that already exist, and
# asks before replacing settings.nix.
#
# Adding a per-machine choice: add a question in the QUESTIONS section below
# (ask_choice / ask_yes_no) that appends its `my.*` line to `settings`.
set -euo pipefail

cd "$(dirname "$0")"

# ---------------------------------------------------------------- helpers
# ask <prompt> <default>: prints the answer (the default on empty input).
ask() {
  local answer
  read -r -p "$1 [$2]: " answer
  echo "${answer:-$2}"
}

# ask_choice <prompt> <default> <choice>...: asks until the answer is one of
# the choices.
ask_choice() {
  local prompt="$1" default="$2" answer
  shift 2
  while true; do
    answer=$(ask "$prompt ($*)" "$default")
    for choice in "$@"; do
      if [ "$answer" = "$choice" ]; then echo "$answer"; return; fi
    done
    echo "  choose one of: $*" >&2
  done
}

# ask_yes_no <prompt> <y|n>: prints true or false.
ask_yes_no() {
  local answer
  while true; do
    answer=$(ask "$1 (y/n)" "$2")
    case "$answer" in
      y | Y | yes) echo true; return ;;
      n | N | no) echo false; return ;;
    esac
  done
}

# ------------------------------------------------------------ machine name
current=$(hostname)
# The installer's default name says nothing about the machine: no default.
[ "$current" = "nixos" ] && current=""
existing=$(find machines -mindepth 1 -maxdepth 1 -type d -printf '%f ' 2>/dev/null)
[ -n "$existing" ] && echo "Machines already in this repo: $existing"
while true; do
  host=$(ask "Machine name (lowercase letters, digits, -)" "$current")
  [[ "$host" =~ ^[a-z0-9][a-z0-9-]*$ ]] && [ "$host" != "vm" ] && break
  echo "  not a valid name (and 'vm' is taken by the test VM)" >&2
done

dir="machines/$host"
settings_file="$dir/settings.nix"
# Flakes are still "experimental" on a fresh install: switch them on per command.
nix=(nix --extra-experimental-features 'nix-command flakes')
mkdir -p "$dir"

# --------------------------------------------------------------- QUESTIONS
# Each question adds `my.*` lines to `settings`, written to settings.nix.
# Defaults match the modules' defaults.
ask_questions=true
if [ -e "$settings_file" ]; then
  echo "$settings_file already exists:"
  sed 's/^/  /' "$settings_file"
  [ "$(ask_yes_no "Keep it" y)" = true ] && ask_questions=false
fi

if [ "$ask_questions" = true ]; then
  settings=()

  # Kernel: the default boot entry; the other two stay in the boot menu.
  kernel=$(ask_choice "Default kernel" lts lts latest zen)
  settings+=("my.kernel.default = \"$kernel\";")

  # Theme: one of the folders in themes/ (modules/desktop/theme.nix). The
  # list comes from the folder, so a new theme shows up here by itself.
  mapfile -t themes < <(find themes -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)
  theme=$(ask_choice "Theme" dune "${themes[@]}")
  settings+=("my.theme = \"$theme\";")

  {
    echo "# This machine's own choices, written by bootstrap.sh. Edit freely;"
    echo "# every my.* option is declared in modules/ (see AGENTS.md)."
    echo "{"
    for line in "${settings[@]}"; do echo "  $line"; done
    echo "}"
  } > "$settings_file"
  echo "wrote $settings_file"
fi

# ---------------------------------------------------- generated hardware files
if [ ! -e "$dir/hardware-configuration.nix" ]; then
  if [ -e /etc/nixos/hardware-configuration.nix ]; then
    cp /etc/nixos/hardware-configuration.nix "$dir/"
    echo "copied the installer's hardware-configuration.nix"
  else
    echo "no /etc/nixos/hardware-configuration.nix: disks will be found by label"
  fi
fi

if [ ! -s "$dir/facter.json" ]; then
  echo "writing hardware report (needs sudo)..."
  # The redirect runs as me on purpose, so the file in the repo is mine.
  # shellcheck disable=SC2024
  sudo "${nix[@]}" run nixpkgs#nixos-facter > "$dir/facter.json.tmp"
  mv "$dir/facter.json.tmp" "$dir/facter.json"
fi

# ------------------------------------------------------------------- build
# A flake only sees files git knows about.
"${nix[@]}" shell nixpkgs#git -c git add "$dir"

echo "building $host (the first build downloads a lot)..."
sudo nixos-rebuild boot --flake ".#$host" \
  --option extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true

cat <<EOF

Done. Reboot to start the new system:  sudo reboot
Then commit machines/$host/ and git push.
EOF
