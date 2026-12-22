---
name: software
description: >
  Finding, trying and installing software on this NixOS machine. Use when a
  command is missing ("command not found"), when the user wants a program,
  font, library or tool, when choosing between stable and newer versions, or
  when a project needs a compiler or language runtime. Never use nix-env,
  nix profile install, pip install --user, npm -g or curl | sh installers.
---

# Software on this machine

Everything installed comes from the config in `$NIXCONFIG` (see the
**nixos-system** skill for applying changes and permissions).

## Find it

```sh
nix search nixpkgs <words>            # name, version, description
nix eval nixpkgs#<name>.meta.description --raw
```

Package names can differ from command names (`fd` is `fd`, `rg` is
`ripgrep`, `convert` is `imagemagick`). <https://search.nixos.org> also
lists NixOS and Home Manager *options* (`programs.<name>.enable` is often
better than a bare package: it also writes the config).

## Use it once, without installing

```sh
nix shell nixpkgs#<name> -c <command> ...     # one command
nix shell nixpkgs#<a> nixpkgs#<b>             # a shell that has both
nix run nixpkgs#<name> -- <args>              # the package's main program
```

Prefer this for one-off tools an agent needs (jq is installed; things like
`imagemagick`, `ffmpeg`, `pdftk` may not be). It downloads to the Nix store
and leaves nothing installed.

## Install it for good

Pick the file by where the package comes from:

| Source | File | Form |
|---|---|---|
| stable nixpkgs (default) | the topic's file: `home/*.nix` for user programs (`home.packages`, `programs.<x>`), `modules/desktop/apps.nix` / `modules/<topic>/` for system-wide | `pkgs.<name>` |
| newer, from nixos-unstable | `modules/packages/unstable.nix` | `pkgs.unstable.<name>` |
| a project's own flake | input in `flake.nix` + `modules/packages/flake-packages.nix` (and its binary cache) | `inputs.<x>.packages.${system}.<name>` |
| a switchable group (games, creative apps, VMs) | `modules/optional/` behind a `my.*` option | |

Add a short comment saying what it is for. Then build and, with the user's
OK, `rebuild`.

Unfree packages (Steam, Discord, NVIDIA) are allowed in this config.

## Language toolchains: never global

Compilers, interpreters and build tools (gcc, clang, python, node, cargo,
go, cmake, ...) are **not** installed system-wide. They belong to the
project: a `flake.nix` devShell, loaded by direnv when entering the folder.
See the **projects** skill. For a quick script: `nix shell nixpkgs#python3
-c python3 script.py`.

## Things that don't work here like on other distros

- Prebuilt Linux binaries (downloaded executables, pip wheels with native
  code, AppImages) often fail: no `/lib64/ld-linux...`. Look for the nixpkgs
  package first; `nix-ld` and `steam-run` are fallbacks only if installed.
- `/usr/bin` and `/usr/lib` are nearly empty; programs live in
  `/run/current-system/sw` and `~/.nix-profile`/`/etc/profiles/per-user`.
  Scripts should use `#!/usr/bin/env bash`, not `#!/bin/bash`.
- `which <cmd>` points into `/nix/store/...`: that's normal.
- Programs don't update themselves (the Nix store is read-only, and
  `flake.lock` pins every version). Newer versions come from updating the
  lock (`nix flake update [input]` in `$NIXCONFIG`) and rebuilding. Claude
  Code and Codex: `update-agents` (updates their two inputs, rebuilds,
  commits flake.lock only if the rebuild worked; `--no-rebuild` to just
  commit). Running it rebuilds, so ask the user first. Don't install a
  second copy with npm or mise.

## A program from its own installer (not Nix)

Some tools only come from their vendor's installer (a work CLI, Devin's
`curl | bash`). Only with the user's OK; then put the one program on PATH
by its full path, not its folder (`~/.local/bin` isn't on PATH):

```nix
# ~/.nixos-local/home/programs.nix on every machine (NixOS:
# /etc/nixos/local; Mac, other distros: ~/.config/nixconfig-machine/local)
{ my.programs = [ "~/.local/bin/devin" ]; }
```

`rebuild`. It's linked into the profile, after Nix's programs (a name Nix
also has comes from Nix); the link holds only the path, so the tool's own
updates need no rebuild.
