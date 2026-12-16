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
- **decided**: for now, **nothing** from unstable and no project flakes. Don't add
  those inputs until a package actually needs them.
  - Hyprland and Quickshell: stable (26.11) has the same versions as unstable
    (Hyprland 0.57.2, Quickshell 0.3.2, checked 2026-12-15), so stable is enough.
    Quickshell talks to Hyprland over its IPC socket and isn't built against
    it, so the two don't need a matched pair from one flake.
- How to add newer versions later, when needed:
  - a package I want at the latest version: add a `nixos-unstable` input and
    use `pkgs-unstable.<name>` for just that package.
  - a fast-moving project that ships its own flake: add it as its own input,
    following our nixpkgs (`inputs.<x>.inputs.nixpkgs.follows`), plus the
    project's binary cache if it has one, so we download instead of compiling.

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
- **open**: manage dotfiles (shell, git, starship, yazi, ...) declaratively with
  Home Manager, instead of loose files in `~/.config`. Recommended: Home Manager
  as a NixOS module (one rebuild does system + dotfiles), and for configs I
  tweak often (e.g. Hyprland) keep the plain config file in this repo, linked
  live so edits apply without a rebuild.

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
