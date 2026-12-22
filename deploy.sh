#!/usr/bin/env bash
# Build machines on THIS computer and switch them over SSH, so the machines
# themselves don't have to build anything.
#
#   ./deploy.sh <user@address>... [switch|boot|test]
#   ./deploy.sh <user>@laptop.local
#   ./deploy.sh me@server1 me@server2 me@server3 me@server4
#
#   switch (default)  activate now and make it the boot default
#   boot              only make it the boot default (next reboot; NixOS only)
#   test              activate now, but boot the old one next time (NixOS only)
#
# Each machine is looked at first: NixOS (it has /etc/NIXOS) gets its whole
# system; another Linux distro (Ubuntu, ...; set up by bootstrap.sh) gets
# my Home Manager setup (homeConfigurations.linux), no sudo. Several
# machines: one after another; the build is shared when their settings are
# the same (Nix builds each result once).
#
# Steps, for each machine:
#   1. fetch the machine's own files (they are not in the repo): NixOS:
#      /etc/nixos (hardware, hardware report, settings, local/); another
#      distro: ~/.config/nixconfig-machine (settings, local/). First commit
#      what changed in its local/ (home/bin/nixos-local).
#   2. build it from this repo with that folder (flake.nix, inputs.machine)
#   3. copy it (and everything it needs) into the machine's /nix/store; the
#      machine must trust my user for that (NixOS: nix.settings.trusted-users
#      in modules/system/nix.nix, the wheel group; another distro:
#      bootstrap.sh adds it to /etc/nix/nix.conf)
#   4. update the machine's copy of this repo (~/.local/share/nixconfig) with
#      git push, because live dotfiles (home/config) are linked from there;
#      only committed work is sent
#   5. activate it there (NixOS: sudo asks for the machine's password; for
#      automation, SUDO_PASSWORD=... is used instead if set)
set -euo pipefail

if [ $# -lt 1 ]; then
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi
# The last argument is the action if it's one of the three.
action=switch
case ${!#} in
  switch | boot | test) action=${!#}; set -- "${@:1:$#-1}" ;;
esac
[ $# -ge 1 ] || { echo "no machine given" >&2; exit 1; }
cd "$(dirname "$0")"

# The machine's own files, copied here (removed at the end).
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# push_repo <addr>: the machine's checkout follows ours (step 4).
push_repo() {
  echo "==> Updating $1:~/.local/share/nixconfig"
  [ -z "$(git status --porcelain --untracked-files=no)" ] ||
    echo "    (uncommitted changes here are not sent)"
  # updateInstead: the machine's checked-out files follow the push (it
  # refuses if someone changed files there, rather than overwrite them).
  ssh "$1" 'git -C ~/.local/share/nixconfig config receive.denyCurrentBranch updateInstead'
  git push --quiet "$1:.local/share/nixconfig" HEAD:main
}

# copy_to <addr> <path>: step 3. Packages built here have no signature (a
# machine only trusts what it built itself or what a cache signed), and nix
# copy asks the target to check signatures. --no-check-sigs skips that; the
# target allows it only because it trusts our user.
copy_to() {
  echo "==> Copying to $1"
  nix copy --no-check-sigs --to "ssh-ng://$1" "$2"
}

deploy_nixos() {
  local addr=$1 machine=$tmp/$1 host out activate
  echo "==> Fetching $addr:/etc/nixos"
  mkdir -p "$machine"
  # Its local/ settings repo first: commit what changed there ("|| true": a
  # machine whose checkout doesn't have the script yet).
  # (In single quotes, so $(hostname) and $(date) run there.)
  ssh "$addr" '~/.local/share/nixconfig/home/bin/nixos-local commit "$(hostname): deploy '"$action"', $(date "+%Y-%m-%d %H:%M")" 2>/dev/null || true'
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
  copy_to "$addr" "$out"
  push_repo "$addr"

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
}

# Another distro: my Home Manager setup only (bootstrap.sh set it up there).
deploy_home() {
  local addr=$1 machine=$tmp/$1 out
  if [ "$action" != switch ]; then
    echo "$addr isn't NixOS: only switch is possible there (no boot loader of ours)" >&2
    return 1
  fi
  # Built here, for this computer's platform: the machine must match.
  if [ "$(ssh "$addr" uname -m)" != "$(uname -m)" ]; then
    echo "$addr is $(ssh "$addr" uname -m), this computer $(uname -m): run \`rebuild --pull\` there instead" >&2
    return 1
  fi
  echo "==> Fetching $addr:~/.config/nixconfig-machine"
  mkdir -p "$machine"
  ssh "$addr" '~/.local/share/nixconfig/home/bin/nixos-local commit "$(hostname): deploy, $(date "+%Y-%m-%d %H:%M")" 2>/dev/null || true'
  ssh "$addr" 'cd ~/.config/nixconfig-machine && tar cf - --exclude=.git $(ls -d settings.nix local 2>/dev/null)' |
    tar xf - -C "$machine"
  [ -e "$machine/settings.nix" ] || {
    echo "$addr has no ~/.config/nixconfig-machine/settings.nix: run bootstrap.sh there first" >&2
    return 1
  }

  echo "==> Building $addr (Home Manager)"
  out=$(nix build --no-link --print-out-paths \
    ".#homeConfigurations.linux.activationPackage" \
    --override-input machine "path:$machine")
  copy_to "$addr" "$out"
  push_repo "$addr"

  echo "==> Activating"
  # -b's equivalent: a file in the way of a link is moved aside as
  # <file>.hm-backup (as `rebuild` does).
  ssh "$addr" "HOME_MANAGER_BACKUP_EXT=hm-backup $out/activate"
  echo "==> $addr is on $(basename "$out")"
}

# deploy_one <addr>: which kind of machine, then its deploy.
deploy_one() {
  # (In single quotes: the test runs there.)
  case $(ssh "$1" 'if [ -e /etc/NIXOS ]; then echo nixos; else uname -s; fi') in
    nixos) deploy_nixos "$1" ;;
    Linux) deploy_home "$1" ;;
    Darwin) echo "$1 is a Mac: it can't be built here; run \`rebuild --pull\` on it" >&2; return 1 ;;
    *) echo "couldn't tell what $1 is" >&2; return 1 ;;
  esac
}

# One machine failing doesn't stop the others. Each runs in a subshell with
# set -e (bash ignores set -e inside `f || ...`, so a failed build would
# go on to copying), and its status is read afterwards.
failed=()
for addr in "$@"; do
  set +e
  (set -e; deploy_one "$addr")
  status=$?
  set -e
  [ $status -eq 0 ] || failed+=("$addr")
done
if [ ${#failed[@]} -gt 0 ]; then
  echo "==> not deployed: ${failed[*]}" >&2
  exit 1
fi
