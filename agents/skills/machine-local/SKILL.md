---
name: machine-local
description: >
  This machine's own NixOS settings, kept outside the shared config repo in
  /etc/nixos/local (also ~/.nixos-local): extra drives and network shares,
  machine-only packages and services, hardware quirks, dual-boot entries,
  printers, opened ports, overriding a shared default on this machine only,
  and Home Manager settings for this machine (local/home/). Use when a
  change should apply to this one machine and not every machine; covers the
  file layout, examples, secrets, applying (rebuild), and the folder's own
  git history.
---

# This machine's own settings (`/etc/nixos/local`)

The shared configuration (`$NIXCONFIG`, a public repo) is the same on every
machine. What only this machine needs goes in **`/etc/nixos/local/`**,
also reachable as **`~/.nixos-local`**. It belongs to the user (no sudo to
edit) and is its own git repo, never pushed anywhere.

```
/etc/nixos/local/
  README.md
  *.nix          NixOS modules: every one is part of this machine's build
  home/*.nix     Home Manager modules for the main user, same idea
```

- **Every `*.nix` file counts** (not hidden ones), read at each build by
  `flake.nix` (mkHost). One topic per file: `drives.nix`, `printers.nix`,
  `ollama.nix`. Deleting a file removes its settings at the next rebuild.
- The rest of `/etc/nixos` is written by tools, not by hand:
  `settings.nix` (bootstrap.sh's answers: hostname, `my.*`; rewritten when
  bootstrap runs again), `hardware-configuration.nix` (the installer's),
  `facter.json` (the hardware report). Leave them alone; put changes here.
- Which files this machine has: `~/.agents/skills/this-machine/SKILL.md`.

## Belongs here, or in the shared repo?

| Here (this machine only) | Shared repo (`$NIXCONFIG`, every machine) |
|---|---|
| a drive, a NAS share, this PC's fan or RGB control | how drives are handled in general |
| a package only wanted on this machine | software everyone gets |
| a service run on this machine (game server, Ollama, Sunshine) | desktop behaviour, scripts, the bar |
| this board's kernel parameter, a udev rule for one device | hardware detection that works for any machine |
| turning a shared default off here (`my.gaming.lutris = false;`) | a new choice every machine should be asked (a `my.*` option + a bootstrap question) |

Nothing here that identifies this machine ever goes into `$NIXCONFIG`.

## Examples

A file is a NixOS module: an attribute set, or a function of
`{ config, lib, pkgs, ... }` when it needs those.

**A drive** (find the UUID with `lsblk -f`). `nofail`: boot on without
it when it's unplugged; the timeouts keep that wait short.
```nix
# drives.nix
{
  fileSystems."/mnt/external1" = {
    device = "/dev/disk/by-uuid/<uuid>";
    fsType = "btrfs";
    options = [ "noatime" "compress=zstd:1" "nofail"
                "x-systemd.device-timeout=10" "x-systemd.mount-timeout=10" ];
  };
}
```

**Packages and a service:**
```nix
# extras.nix
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.freecad ];
  services.ollama = { enable = true; package = pkgs.ollama-cuda; };
  networking.firewall.allowedTCPPorts = [ 25565 ];
}
```

**Overriding a shared setting:** a value set both here and in the shared
config is a conflict and the build stops. `lib.mkForce` makes this one win.
Lists (packages, kernel parameters, ports) don't conflict: they add up.
```nix
# overrides.nix
{ lib, ... }:
{
  my.gaming.lutris = false;                          # a my.* option: plain value
  boot.loader.timeout = lib.mkForce 5;               # a value the repo sets
  boot.kernelParams = [ "amd_pstate=active" ];       # adds to the repo's list
}
```

**Home Manager, this machine only** (`home/` subfolder):
```nix
# home/apps.nix
{ pkgs, ... }:
{
  home.packages = [ pkgs.prusa-slicer ];
}
```

**Programs from outside Nix** (a vendor's installer, e.g. Devin's), each
by its full path, only those (not their folder; `~/.local/bin` isn't on
PATH):
```nix
# home/programs.nix
{
  my.programs = [ "~/.local/bin/devin" ];
}
```
On a Mac or another distro this folder is
`~/.config/nixconfig-machine/local` (still `~/.nixos-local`); bootstrap
writes `home/programs.nix` there from the programs the old PATH had.

## Secrets

**Never put a password, key or token in these files.** Every build copies
all of `/etc/nixos` into the Nix store, which every user can read. Secrets
go in **`/var/lib/secrets/`** (root only; writing there needs sudo), and
the setting names the file:
```nix
fileSystems."/mnt/nas" = {
  device = "//nas/share"; fsType = "cifs";
  options = [ "credentials=/var/lib/secrets/nas" "nofail" "x-systemd.automount" ];
};
```

## Applying, history, undo

- **Check it builds** (no sudo):
  `nixos-rebuild build --flake "$NIXCONFIG#machine" --override-input machine path:/etc/nixos`
- **Apply:** `rebuild` (or `rebuild test`); it needs sudo, so **ask the
  user first**. It first commits whatever changed here
  (`nixos-local commit`, message: host, action, time), so every build has
  its snapshot in this folder's history. `deploy.sh` does the same on the
  target machine before fetching its files.
- **History:** `nixos-local log`, or plain `git -C /etc/nixos/local log -p`.
- **Undo a change:** `git -C /etc/nixos/local revert <commit>` (or edit the
  file back), then rebuild. Booting an older generation from the boot menu
  also works: each generation was built from the folder as it was then.
- Editing these files is free (they're the user's); applying them is a
  system change, as with the shared repo.

The folder is made at boot and on every switch, owned by the main user
(`modules/system/machine-local.nix`); `home/bin/nixos-local` makes the git
repo the first time something is committed.
