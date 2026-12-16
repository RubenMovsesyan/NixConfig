# NixConfig

NixOS configuration, as a flake. Every machine runs the same configuration;
only the hostname differs. Each one can also be built and booted as a VM.

```
flake.nix             entry point: inputs (nixpkgs) and the list of machines
flake.lock            exact pinned versions (commit it)
modules/common.nix    user, packages, settings: everything you actually use
modules/hardware.nix  generic hardware support (no per-machine hardware file)
modules/unstable.nix  packages taken from nixos-unstable (pkgs.unstable.<name>)
modules/flake-packages.nix  packages taken from a project's own flake
modules/vm.nix        settings used only in VM builds (RAM, cores, test password)
NOTES.md              features wanted, decided vs open
AGENTS.md             how the repo is organised (CLAUDE.md links to it)
```

Machines: `rmlaptop`. To add one, add a line to `nixosConfigurations` in
`flake.nix`.

## Develop in a VM (from any Linux with Nix installed)

```sh
nix flake check                                                 # does everything evaluate?
nix run .#nixosConfigurations.rmlaptop.config.system.build.vm   # build and boot the VM
```

Log in as `rmovs` / `test`. The VM's disk is `<hostname>.qcow2` in this
folder; delete it to start from a clean disk.

## Install on a new machine

Requires a UEFI machine. Partition so that `modules/hardware.nix` finds the disks:

Make the EFI partition at least 2 GB (each generation keeps several kernels in it).

```sh
mkfs.fat -F 32 -n boot /dev/<efi-partition>
mkfs.ext4 -L nixos /dev/<root-partition>
```

Then mount them at `/mnt` and `/mnt/boot`, clone this repo, and run
`nixos-install --flake .#<host>`.

## Update a running machine

```sh
sudo nixos-rebuild switch --flake .#<host>   # build and activate
sudo nixos-rebuild test   --flake .#<host>   # activate, but don't make it the boot default
sudo nixos-rebuild switch --rollback         # back to the previous generation
```
