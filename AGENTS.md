# AGENTS.md

Ruben's NixOS configuration, as a flake. Ruben is learning NixOS and the Nix
language while building it: explain Nix concepts as they come up, and keep
the explanatory comments in the `.nix` files.

## Layout

```
flake.nix                    inputs, binary caches, machines (mkHost), templates
bootstrap.sh                 switch a freshly installed machine to this config
deploy.sh                    build a machine here, switch it over SSH
flake.lock                   exact pinned versions of every input
NOTES.md                     features wanted: decided / open / later. The plan.
README.md                    commands: VM testing, installing, updating

modules/                     NixOS (system-wide). default.nix lists them all.
  system/                    nix, locale, users, home-manager, hardware,
                             disks-by-label (disks when a machine has no
                             installer hardware file),
                             kernel (+ Limine), nvidia, laptop, peripherals,
                             networking, security
  desktop/                   Hyprland, portals, audio, fonts, everyday apps,
                             theme.nix (my.theme -> Stylix)
  packages/unstable.nix      packages from nixos-unstable (pkgs.unstable.<name>)
  packages/flake-packages.nix  packages from projects' own flakes + their caches
  optional/                  gaming, creative, virtualisation (switchable groups)
  vm.nix                     settings used only in VM builds

home/                        Home Manager (my user). default.nix lists them all.
  shell.nix dev.nix git.nix desktop.nix scripts.nix
  theming/                   what Stylix doesn't theme, from the same theme:
                             Quickshell (theme.json), Hyprland's look + lock
                             screen, Walker; the wallpaper (swaybg)
  apps.nix                   viewers/players + which app opens what (mimeapps)
  config/                    plain config files, linked LIVE into ~/.config
    quickshell/              the bar and widgets (QML): shell.qml, Theme.qml
                             (colours etc. from theming/'s theme.json), bar/,
                             ui/ (shared popup window + controls),
                             network/, bluetooth/, audio/, power/, display/
                             (popup + shared state: Net, Bt, Audio, Power,
                             Display: screens, night light, the lid), osd/ (volume and
                             brightness popup; media keys call `qs ipc`),
                             fingerprint/ (Fingerprints dialog, a normal window;
                             its launcher entry only where there's a reader),
                             notifications/ (the notification service:
                             popups, history panel behind the bar's bell,
                             app rules, do-not-disturb, sounds), status/
                             (our own short messages: a pill from the clock),
                             drives/ (removable drives: mount, open, eject),
                             capture/ (screenshot/recording/text menu,
                             thumbnail; the work is done by home/bin/
                             screenshot, record and screen-text)
  bin/                       my scripts, linked live into ~/.local/bin
  dotfiles.sh                the `dotfiles` command (edit/save/revert)

machines/<host>/             generated per-machine files: the installer's
                             hardware-configuration.nix (disks) and facter.json
themes/                      defaults.nix (everything a theme can set) +
                             <name>/default.nix (16 base16 colours, anything
                             it changes) + its wallpaper
templates/{cpp,python,rust}  project environment templates (nix flake init -t)
```

## How the configuration is organised

- **One configuration for every machine.** Every folder in `machines/` is a
  machine (no hand-written list), plus `vm` for testing. `mkHost` in
  `flake.nix` gives every machine the same modules; machines differ only by hostname, their generated
  files in `machines/<host>/` and their answers to `bootstrap.sh`'s
  questions, stored as `my.*` options in `machines/<host>/settings.nix`.
- **A choice that differs per machine is a question in `bootstrap.sh`.**
  When adding a setting that should vary between machines: declare a `my.*`
  option (with the common case as its default) in the module that uses it,
  then add a question in the QUESTIONS section of `bootstrap.sh` that writes
  that option to `settings.nix`. Don't add per-machine lists to `flake.nix`
  or per-machine flags to the script. Settings that only depend on the
  hardware are detected instead (see "Hardware is generic"), not asked.
- **Our own options live under `my.*`**, declared in the module that uses them
  (`my.kernel.default`, `my.ssh.enable`, `my.laptop.chargeLimit`,
  `my.nvidia.enable`, `my.gaming.*`, `my.creative.*`, `my.virtualisation.*`,
  `my.theme`; in Home Manager: `my.dotfiles.repo`, `my.palette`). Toggles go there, not in
  comments.
- **Hardware is generic.** Disks come from the installer's generated
  `machines/<host>/hardware-configuration.nix` when it exists (normal
  install, then switch), otherwise by label (`nixos`, `boot`); mkHost picks
  one. Drivers come from the installer's driver set plus the facter report. Things that
  depend on hardware detect it (NVIDIA from the report; laptop services check
  for a battery at runtime) instead of being set per machine.
- **Where a package comes from decides which file it goes in:**
  - stable (default): the topic module, or `home/*.nix` for user programs
  - nixos-unstable: `modules/packages/unstable.nix`
  - a project's own flake: input in `flake.nix` (follow our nixpkgs unless
    the flake has a binary cache), package + cache in `flake-packages.nix`
- **Key bindings** (`home/config/hypr/bindings/`) are made with
  `my.bind(keys, "Section: what it does", action)`, not plain `hl.bind`:
  the description is what the cheat sheet (Super+K, the Walker menu in
  `home/bin/keybindings-menu`) lists and searches.
- **Dotfiles:** settings Home Manager has options for are written in Nix
  (`home/*.nix`, read-only result; `dotfiles edit|save|revert` to
  experiment). Everything else is a plain file in `home/config/`, linked live
  with `live "config/..."`, so edits apply without a rebuild.
- **No language toolchains globally** (compilers, interpreters, build tools).
  They belong in project devShells (`templates/`). Neovim gets the few it
  needs on its own PATH only (`programs.neovim.extraPackages`).
- **VM-only settings** go inside `virtualisation.vmVariant` in `modules/vm.nix`.
  The VM mounts this repo at `/mnt/nixconfig`, so live dotfiles work there and
  edits made in the VM land in the repo. It also has simulated Wi-Fi (fake
  access points in their own network namespace), a sound card plus a
  second virtual output, a fake battery (test_power), simulated Bluetooth
  (BlueZ's btvirt controllers) and a simulated fingerprint reader
  (libfprint's virtual device, `fp-virtual`) for the bar's widgets.
- **`system.stateVersion` / `home.stateVersion` are never bumped.**

## Workflow

1. Features are discussed first and recorded in `NOTES.md`, then built
   together, rather than built one at a time.
2. Test every change in a VM before it touches real hardware. Then test on
   the laptop (rmlaptop) with `./deploy.sh` from the desktop: build here,
   send over SSH, check on the laptop over SSH (don't pull/build there):
   ```sh
   nix flake check
   nix run .#nixosConfigurations.vm.config.system.build.vm
   ```
3. Commit after every change, on `main`. Keep `NOTES.md`, `README.md` and this
   file in step with the code.

A flake only sees files that git tracks: `git add` new files before building.
