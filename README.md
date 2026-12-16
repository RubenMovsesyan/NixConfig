# NixConfig

NixOS configuration, as a flake. Every machine runs the same configuration;
machines differ only by name, a generated hardware report and a few `my.*`
options. Each one can also be built and booted as a VM. See `AGENTS.md` for
how the repo is organised and `NOTES.md` for what's planned.

Machines: `rmlaptop`. To add one, add a line to `nixosConfigurations` in
`flake.nix`.

## Develop in a VM (from any Linux with Nix installed)

```sh
nix flake check                                                 # does everything evaluate?
nix run .#nixosConfigurations.rmlaptop.config.system.build.vm   # build and boot the VM
```

Log in as `rmovs` / `test`; on the first console Hyprland starts by itself.
The repo is mounted in the VM at `/mnt/nixconfig`, so config files linked live
(home/config) can be edited from inside the VM. The VM's disk is
`<hostname>.qcow2` in this folder; delete it to start from a clean disk.

## Install on a new machine

Requires a UEFI machine. Boot the NixOS installer, then partition so that
`modules/system/hardware.nix` finds the disks. Make the EFI partition at least
2 GB (each generation keeps several kernels in it):

```sh
mkfs.fat -F 32 -n boot /dev/<efi-partition>
mkfs.ext4 -L nixos /dev/<root-partition>
mount /dev/disk/by-label/nixos /mnt
mount --mkdir /dev/disk/by-label/boot /mnt/boot
```

Clone this repo straight to where it will live (the live-linked configs
point there), add the machine to `flake.nix` if it's new, write its hardware
report and install:

```sh
git clone <this repo> /mnt/home/rmovs/Projects/NixConfig
cd /mnt/home/rmovs/Projects/NixConfig
sudo nix run nixpkgs#nixos-facter > facter/<host>.json && git add facter
sudo nixos-install --flake .#<host> --accept-flake-config   # asks for a root password
sudo nixos-enter --root /mnt -c 'passwd rmovs'              # my password (SSH is key-only)
sudo chown -R 1000:100 /mnt/home/rmovs                       # rmovs:users
```

After the first boot: `sudo tailscale up`.

## Update a running machine

```sh
nix flake update                             # newer versions of everything (commit flake.lock)
nix flake update claude-code                 # or just one input
sudo nixos-rebuild switch --flake .          # build and activate (machine = hostname)
sudo nixos-rebuild test   --flake .          # activate, but don't make it the boot default
sudo nixos-rebuild switch --rollback         # back to the previous generation
```

## New project environment

```sh
nix flake init -t ~/Projects/NixConfig#cpp   # or #python, #rust
direnv allow
```
