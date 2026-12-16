#!/usr/bin/env bash
# Switch a freshly installed NixOS machine to this configuration.
#
#   ./bootstrap.sh <hostname>
#
# Run it from the repo, on the new machine, after a normal NixOS install
# (graphical installer, user `rmovs`). It:
#   1. records the machine's generated files in machines/<hostname>/:
#      the installer's hardware-configuration.nix (disks) and a nixos-facter
#      hardware report (drivers, NVIDIA, ...)
#   2. builds this config as the next boot (Limine, Hyprland, everything)
# Then reboot. Safe to run again: it keeps files that already exist.
set -euo pipefail

host="${1:-}"
if [ -z "$host" ]; then
  echo "usage: ./bootstrap.sh <hostname>   (e.g. rmlaptop)" >&2
  exit 1
fi

cd "$(dirname "$0")"
dir="machines/$host"
# Flakes are still "experimental" on a fresh install: switch them on per command.
nix=(nix --extra-experimental-features 'nix-command flakes')

mkdir -p "$dir"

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

# A flake only sees files git knows about.
"${nix[@]}" shell nixpkgs#git -c git add "$dir"

echo "building $host (the first build downloads a lot)..."
sudo nixos-rebuild boot --flake ".#$host" \
  --option extra-experimental-features 'nix-command flakes' \
  --option accept-flake-config true

cat <<EOF

Done. Reboot to start the new system:  sudo reboot
Then commit machines/$host/ and get it back to the main copy of this repo.
EOF
