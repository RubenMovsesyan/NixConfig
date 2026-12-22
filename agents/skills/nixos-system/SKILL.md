---
name: nixos-system
description: >
  How this NixOS machine is built and changed. Use before changing anything
  about the system or the user's setup: installed software, services,
  settings, dotfiles in ~/.config, my scripts (home/bin), the kernel, boot,
  users, or this machine's own settings (/etc/nixos). Covers where the
  config lives ($NIXCONFIG), which file a change belongs in, live files vs
  Nix, applying a change (rebuild), rolling back, the my.* options, and
  what needs the user's OK (sudo).
---

# This machine's NixOS configuration

The whole system and the user's home are built from one flake, checked out
at **`$NIXCONFIG`** (`~/.local/share/nixconfig`). Nothing is installed or
configured by hand: a change is an edit to that repo (or to a live file it
links), then a rebuild. Read `$NIXCONFIG/AGENTS.md` for the repo's own
rules; this skill is the short version for working on the running machine.

## Permissions

- **Free to do:** read anything; edit files in `$NIXCONFIG` and in
  `~/.config`; build (`nix build`, `nixos-rebuild build`, no sudo); run
  user programs and `systemctl --user`; `qs ipc` and `hyprctl`; commit to
  the repo.
- **Ask the user first:** anything with **sudo**. That includes `rebuild`
  in every form (it activates a system), editing `/etc/nixos` (except
  `/etc/nixos/local`, which is the user's: the machine-local skill),
  `nix-collect-garbage -d`/deleting generations, `systemctl` (system
  units), and writing outside `$HOME`. Say exactly what will run.
- **Ask before pushing** the repo: it is public. Never commit anything that
  identifies a device or person (serials, monitor descriptions, IP or MAC
  addresses, emails, hardware reports): those belong in `/etc/nixos` or
  in machine-local files.

## Where a change goes

| Change | Where | Applies |
|---|---|---|
| Hyprland, Quickshell bar, Walker, btop, nvim, yazi, tmux, zsh files | `$NIXCONFIG/home/config/<app>/` (linked live into `~/.config`) | immediately (reload the app) |
| My scripts | `$NIXCONFIG/home/bin/` (on PATH as links to these files: home/scripts.nix; a new script needs a rebuild) | immediately |
| Settings Home Manager has options for (git, foot, starship, ...) | `$NIXCONFIG/home/*.nix` | rebuild |
| System packages, services, hardware, boot | `$NIXCONFIG/modules/<topic>/` | rebuild |
| A choice that differs per machine | a `my.*` option + this machine's `/etc/nixos/settings.nix` | rebuild (sudo to edit) |
| Anything only this machine needs (drives, a service, a package, a quirk, a shared default off here) | `/etc/nixos/local/*.nix` (`~/.nixos-local`; the **machine-local** skill) | rebuild |
| Monitor layout/scale on this machine | `~/.local/state/hypr/monitors.lua` (the Displays popup writes it; not in the repo) | `hyprctl reload` |
| Agent skills | `$NIXCONFIG/agents/skills/<name>/` (whole folders linked live) | immediately |
| Generated facts (this-machine skill) | `home/agents.nix`, `agents/reference.nix` | rebuild |

Details: [layout.md](layout.md). Packages: the **software** skill.
The `my.*` options and their values on this machine:
`~/.agents/skills/this-machine/options.md` (the generated **this-machine**
skill, always current).

## Home folders

Documents, Downloads, Pictures (screenshots in `Screenshots/`), Videos
(recordings in `Recordings/`), Projects (where projects usually go; not
a rule), **Scratch** and Games (Heroic/Lutris installs).

- **`~/Scratch`**: for things to keep across reboots for a while that
  may be wiped any time. Put temporary work there when it should survive
  a reboot; never store anything precious there. Nothing cleans it
  automatically.
- **`/tmp`**: for things that needn't survive a boot.

The folders are declared in `home/folders.nix` (xdg.userDirs); their
paths are in `$XDG_<NAME>_DIR` (e.g. `$XDG_SCRATCH_DIR`).

## Applying and undoing

- Check a change builds, without sudo:
  `nixos-rebuild build --flake "$NIXCONFIG#machine" --override-input machine path:/etc/nixos`
  (or `nix flake check "$NIXCONFIG"` for every configuration).
- Apply (with the user's OK): `rebuild test` (active now, old system on
  next boot: safest), `rebuild` (switch, and the boot default), `rebuild
  boot` (next boot only).
- Undo: [applying.md](applying.md) (rollback, generations, boot menu).

## Rules that keep the system sound

- Never install with `nix profile install`/`nix-env`: add it to the config.
- No compilers/interpreters globally: they go in a project's devShell
  (**projects** skill). Try a program with `nix shell nixpkgs#<name>`.
- Never bump `system.stateVersion` or `home.stateVersion`.
- New files in the repo must be `git add`ed before a build sees them (a
  flake only sees tracked files). Stage files by name, not `git add -A`.
- Keep the explanatory comments in `.nix` files; the user is learning Nix.
- Commit each change in `$NIXCONFIG` with a message saying why.
