# What I want from this NixOS setup

The running list of features, collected while exploring. Once it is complete
we build it in one go and test it in the VM.

Status: **decided** = build it; **open** = still to settle.

## System

- **decided**: one configuration for every machine; hardware handled
  generically (`modules/hardware.nix`). Only exception allowed: things like the
  desktop's NVIDIA driver, added per machine through `mkHost`'s second argument.
- **decided**: develop and test everything in a VM first, then deploy to the old
  laptop, then the main desktop.

## Package versions

- **decided**: stable base, `nixos-26.11`. Everything comes from here unless
  listed otherwise.
- **built**: each of these has its own place, empty for now:
  - `modules/unstable.nix`: packages from `nixos-unstable` (input already in
    `flake.nix`; any module can use `pkgs.unstable.<name>`).
  - `modules/flake-packages.nix`: packages from a project's own flake, plus its
    binary cache. The input goes in `flake.nix`, following our nixpkgs.
- **decided**: for now, **nothing** is listed in either.
  - Hyprland and Quickshell: stable (26.11) has the same versions as unstable
    (Hyprland 0.57.2, Quickshell 0.3.2, checked 2026-12-15), so stable is enough.
    Quickshell talks to Hyprland over its IPC socket and isn't built against
    it, so the two don't need a matched pair from one flake.

## Global environment (available in every directory)

- **decided**: general tools and my terminal setup (shell config, navigation,
  keybindings, prompt) are global, and are the same everywhere, including
  inside project directories.
- **decided**: language toolchains (compilers, interpreters, build tools) are
  **never** installed globally: only through project environments.
- Global tools, from what is installed on the Arch machine today (to confirm):
  git, gh, lazygit, yazi, claude, codex, zoxide, fzf, eza, bat, fd, ripgrep,
  starship, tmux, neovim, btop, jq.
- **decided**: zsh is my login shell (`programs.zsh.enable` +
  `users.users.rmovs.shell = pkgs.zsh`). bash stays installed as a fallback
  (NixOS always includes it, so nothing extra is needed).
- **decided**: Home Manager manages dotfiles (shell, git, starship, yazi, ...),
  as a NixOS module (one rebuild does system + dotfiles), input pinned to
  `release-26.11`. Configs without a Home Manager module are kept as plain
  files in this repo and linked into place.

## Experimenting (sandbox mode)

- **decided (requirement)**: managed configs are read-only by default, but I can
  temporarily make any of them editable, experiment freely, then either
  **save** (into this repo, ready to commit and rebuild) or **revert** (back to
  the managed version).
- **proposed** (confirm when we build): a small command, packaged in this repo:
  - `dotfiles edit <file>`: swap the read-only link for a writable copy,
    remembering the original.
  - `dotfiles save <file>`: copy the edited file into the repo's
    `dotfiles/`, then restore the link. For a plain-file config that is the
    whole change; for a config Home Manager generates from Nix options, the
    saved file is a draft to turn into options (or to keep as a plain file).
  - `dotfiles revert <file>`: throw the copy away, restore the link.
  - `dotfiles status`: list files currently unlocked (a rebuild would
    otherwise fail on them, because Home Manager won't overwrite them).
- System-level experiments need nothing extra:
  - `nixos-rebuild test`: activate a change now without making it the boot
    default; a reboot or a switch back reverts it.
  - the VM, for anything risky.
- **open**: a throwaway config folder for an app (`XDG_CONFIG_HOME` pointing at
  a temp copy), for trying out a config without touching the real one.

## Desktop

- **open**: Hyprland + Quickshell, replacing what Omarchy sets up on the Arch
  machine today (bar, launcher, themes, keybindings, ...). Scope to settle.

## Project environments

- **decided**: each project gets its own environment, defined in the project's
  own repo (`flake.nix` with a `devShells.default`, pinned by its own
  `flake.lock`). It provides:
  - only the tools and exact versions that project needs (clang, python, ...)
  - project-specific environment variables
- **decided**: entering the directory activates it, leaving it removes it
  completely (direnv + nix-direnv, `.envrc` containing `use flake`). It is
  added on top of my normal shell, so global tools, aliases and keybindings
  keep working inside the project.
- **open**: a template for new projects (e.g. `nix flake init -t` from this
  repo), and which languages it should cover (C++ first).
- **open**: project services (databases etc.) without Docker, e.g. devenv.
- **open**: secrets for projects (a git-ignored `.env` loaded by direnv?).
