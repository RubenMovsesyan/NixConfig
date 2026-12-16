#!/usr/bin/env bash
# Switch a freshly installed NixOS machine to this configuration.
#
#   ./bootstrap.sh <hostname> [--kernel lts|latest|zen]
#
# Run it from the repo, on the new machine, after a normal NixOS install
# (graphical installer, user `rmovs`). It:
#   1. records the machine's generated files in machines/<hostname>/:
#      the installer's hardware-configuration.nix (disks) and a nixos-facter
#      hardware report (drivers, NVIDIA, ...)
#   2. with --kernel: sets this machine's default boot kernel in
#      machines/<hostname>/settings.nix (the others stay in the boot menu)
#   3. builds this config as the next boot (Limine, Hyprland, everything)
# Then reboot. Safe to run again: it keeps files that already exist, and
# --kernel on a later run changes the default.
set -euo pipefail

usage() {
  echo "usage: ./bootstrap.sh <hostname> [--kernel lts|latest|zen]" >&2
  echo "   e.g. ./bootstrap.sh rmlaptop --kernel zen" >&2
  exit 1
}

host=""
kernel=""
while [ $# -gt 0 ]; do
  case "$1" in
    --kernel) [ $# -ge 2 ] || usage; kernel="$2"; shift 2 ;;
    -*) usage ;;
    *) [ -z "$host" ] || usage; host="$1"; shift ;;
  esac
done
[ -n "$host" ] || usage
case "$kernel" in
  "" | lts | latest | zen) ;;
  *) echo "unknown kernel '$kernel': choose lts, latest or zen" >&2; exit 1 ;;
esac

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

if [ -n "$kernel" ]; then
  settings="$dir/settings.nix"
  if [ ! -e "$settings" ]; then
    cat > "$settings" <<EOF
# This machine's own choices (my.* options; see modules/ for all of them).
{
  my.kernel.default = "$kernel";
}
EOF
  elif grep -q 'my\.kernel\.default' "$settings"; then
    sed -i "s/my\.kernel\.default = \"[a-z]*\";/my.kernel.default = \"$kernel\";/" "$settings"
  else
    echo "$settings has no kernel choice yet: add this line inside its { }" >&2
    echo "  my.kernel.default = \"$kernel\";" >&2
    exit 1
  fi
  echo "default kernel: $kernel"
fi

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
