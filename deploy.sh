#!/usr/bin/env bash
# Build a machine's system on THIS computer and switch the machine to it
# over SSH, so the machine itself doesn't have to pull or build anything.
#
#   ./deploy.sh <machine> <user@address> [switch|boot|test]
#   ./deploy.sh rmlaptop rmovs@<address>
#
#   switch (default)  activate now and make it the boot default
#   boot              only make it the boot default (next reboot)
#   test              activate now, but boot the old one next time
#
# Steps:
#   1. build machines/<machine>'s system here
#   2. copy it (and everything it needs) into the machine's /nix/store;
#      the machine must trust my user for that (nix.settings.trusted-users
#      in modules/system/nix.nix: the wheel group)
#   3. update the machine's copy of this repo (~/Projects/NixConfig) with
#      git push, because live dotfiles (home/config) are linked from there;
#      only committed work is sent
#   4. activate it there (sudo asks for the machine's password; for
#      automation, SUDO_PASSWORD=... is used instead if set)
set -euo pipefail

if [ $# -lt 2 ]; then
  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi
host=$1
addr=$2
action=${3:-switch}
case $action in switch | boot | test) ;; *) echo "unknown action: $action" >&2; exit 1 ;; esac
cd "$(dirname "$0")"

echo "==> Building $host"
out=$(nix build --no-link --print-out-paths ".#nixosConfigurations.$host.config.system.build.toplevel")

echo "==> Copying to $addr"
# Packages built here have no signature (a machine only trusts what it built
# itself or what a cache signed), and nix copy asks the target to check
# signatures. --no-check-sigs skips that; the target allows it only because
# it trusts our user (nix.settings.trusted-users in modules/system/nix.nix).
nix copy --no-check-sigs --to "ssh-ng://$addr" "$out"

echo "==> Updating $addr:~/Projects/NixConfig"
[ -z "$(git status --porcelain --untracked-files=no)" ] ||
  echo "    (uncommitted changes here are not sent)"
# updateInstead: the machine's checked-out files follow the push (it
# refuses if someone changed files there, rather than overwrite them).
ssh "$addr" 'git -C ~/Projects/NixConfig config receive.denyCurrentBranch updateInstead'
git push --quiet "$addr:Projects/NixConfig" HEAD:main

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
