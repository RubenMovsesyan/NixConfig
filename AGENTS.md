# AGENTS.md

Ruben's NixOS configuration, as a flake. Ruben is learning NixOS and the Nix
language while building it: explain Nix concepts as they come up, and keep
the explanatory comments in the `.nix` files.

## Layout

```
flake.nix                  inputs (nixpkgs etc.) and the list of machines
flake.lock                 exact pinned versions of every input
modules/common.nix         what every machine has: user, packages, settings
modules/hardware.nix       generic hardware support (no per-machine hardware file)
modules/unstable.nix       packages taken from nixos-unstable, and the overlay
                           that provides `pkgs.unstable`
modules/flake-packages.nix packages taken from a project's own flake, plus
                           those projects' binary caches
modules/vm.nix             settings used only in VM builds (virtualisation.vmVariant)
NOTES.md                   features wanted, decided vs open: the build plan
README.md                  commands for VM testing, installing, updating
```

## How the configuration is organised

- **One configuration for every machine.** `mkHost` in `flake.nix` gives every
  machine the same modules; only the hostname differs. Adding a machine is one
  line in `nixosConfigurations`.
- **No per-machine hardware files.** `modules/hardware.nix` finds disks by label
  (`nixos` for root, `boot` for the EFI partition) and includes the installer's
  driver set. Hardware that cannot be generic (e.g. an NVIDIA driver) goes in
  its own module, passed as `mkHost`'s second argument for that machine only.
- **Stable by default.** Packages come from `nixos-26.11`. Where a package
  comes from decides which file it goes in:
  - stable: `modules/common.nix` (or a topic module)
  - nixos-unstable: the list in `modules/unstable.nix`
  - a project's own flake: an input in `flake.nix` that follows our nixpkgs,
    plus its package and binary cache in `modules/flake-packages.nix`
- **VM-only settings** go inside `virtualisation.vmVariant` in `modules/vm.nix`;
  they never reach real machines.
- **No language toolchains globally** (compilers, interpreters, build tools).
  Those belong in each project's own devShell.
- **`system.stateVersion` is never bumped** on upgrades.

## Workflow

1. Features are discussed first and recorded in `NOTES.md` (decided / open),
   then built together, rather than built one at a time.
2. Test every change in a VM before it touches real hardware:
   ```sh
   nix flake check
   nix run .#nixosConfigurations.rmlaptop.config.system.build.vm
   ```
3. Commit after every change, on `main`. Keep `NOTES.md`, `README.md` and this
   file in step with the code.

A flake only sees files that git tracks: `git add` new files before building.
