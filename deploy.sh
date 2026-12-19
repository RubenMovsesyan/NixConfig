#!/usr/bin/env bash
# Build a machine's system on THIS computer and switch the machine to it
# over SSH, so the machine itself doesn't have to build anything.
#
#   ./deploy.sh <user@address> [switch|boot|test]
#   ./deploy.sh <user>@laptop.local
#
#   switch (default)  activate now and make it the boot default
#   boot              only make it the boot default (next reboot)
#   test              activate now, but boot the old one next time
#
# Steps:
#   1. fetch the machine's own files from its /etc/nixos (hardware,
#      hardware report, settings, local/: they are not in the repo) into a
#      temporary folder here, after committing what changed in its local/
#      (home/bin/nixos-local)
#   2. build .#machine from this repo with that folder (flake.nix,
#      inputs.machine)
#   3. copy it (and everything it needs) into the machine's /nix/store;
#      the machine must trust my user for that (nix.settings.trusted-users
#      in modules/system/nix.nix: the wheel group)
#   4. update the machine's copy of this repo (~/.local/share/nixconfig) with
#      git push, because live dotfiles (home/config) are linked from there;
#      only committed work is sent
#   5. activate it there (sudo asks for the machine's password; for
#      automation, SUDO_PASSWORD=... is used instead if set)
set -euo pipefail

if [ $# -lt 1 ]; then
  sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi
addr=$1
action=${2:-switch}
case $action in switch | boot | test) ;; *) echo "unknown action: $action" >&2; exit 1 ;; esac
cd "$(dirname "$0")"

echo "==> Fetching $addr:/etc/nixos"
machine=$(mktemp -d)
trap 'rm -rf "$machine"' EXIT
# Its local/ settings repo first: commit what changed there ("|| true": a
# machine whose checkout doesn't have the script yet).
# (In single quotes, so $(hostname) and $(date) run there.)
ssh "$addr" '~/.local/bin/nixos-local commit "$(hostname): deploy '"$action"', $(date "+%Y-%m-%d %H:%M")" 2>/dev/null || true'
# Whichever of these it has (tar fails on a missing file, so `ls` picks
# the ones that exist); local/ without its git history.
ssh "$addr" 'cd /etc/nixos && tar cf - --exclude=.git $(ls -d hardware-configuration.nix facter.json settings.nix local 2>/dev/null)' |
  tar xf - -C "$machine"
host=$(sed -n 's/.*networking.hostName = "\(.*\)";.*/\1/p' "$machine/settings.nix" 2>/dev/null || true)
host=${host:-$addr}

echo "==> Building $host"
out=$(nix build --no-link --print-out-paths \
  ".#nixosConfigurations.machine.config.system.build.toplevel" \
  --override-input machine "path:$machine")

echo "==> Copying to $addr"
# Packages built here have no signature (a machine only trusts what it built
# itself or what a cache signed), and nix copy asks the target to check
# signatures. --no-check-sigs skips that; the target allows it only because
# it trusts our user (nix.settings.trusted-users in modules/system/nix.nix).
nix copy --no-check-sigs --to "ssh-ng://$addr" "$out"

echo "==> Updating $addr:~/.local/share/nixconfig"
[ -z "$(git status --porcelain --untracked-files=no)" ] ||
  echo "    (uncommitted changes here are not sent)"
# updateInstead: the machine's checked-out files follow the push (it
# refuses if someone changed files there, rather than overwrite them).
ssh "$addr" 'git -C ~/.local/share/nixconfig config receive.denyCurrentBranch updateInstead'
git push --quiet "$addr:.local/share/nixconfig" HEAD:main

echo "==> Activating ($action)"
activate="$out/bin/switch-to-configuration $action"
# switch and boot also record it as the system profile (a new generation
# in the boot menu); test doesn't.
[ "$action" = test ] || activate="nix-env -p /nix/var/nix/profiles/system --set $out && $activate"
if [ -n "${SUDO_PASSWORD:-}" ]; then
  printf '%s\n' "$SUDO_PASSWORD" | ssh "$addr" "sudo -S -p '' sh -c '$activate'"
else
  ssh -t "$addr" "sudo sh -c '$activate'"
fi
echo "==> $host is on $(basename "$out")"
