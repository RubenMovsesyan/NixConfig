# NixConfig

NixOS configuration, as a flake. Every machine runs the same configuration;
machines differ only by name, their generated files in `machines/<host>/` and a
few `my.*` options. Each one can also be built and booted as a VM. See `AGENTS.md` for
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

Requires a UEFI machine (check the firmware settings: UEFI, not Legacy/CSM;
Secure Boot off).

### Normal install, then switch to this config (easiest)

1. Install NixOS with the **graphical installer**, any partitioning (ext4,
   swap, encryption all fine). Create the user **`rmovs`** with my real
   password: the config keeps it. Choosing "No desktop" saves time.
2. On the new system, get this repo and add the machine's generated files:
   ```sh
   nix-shell -p git
   git clone rmovs@<desktop>:Projects/NixConfig ~/Projects/NixConfig
   cd ~/Projects/NixConfig
   mkdir -p machines/<host>
   cp /etc/nixos/hardware-configuration.nix machines/<host>/
   sudo nix --extra-experimental-features 'nix-command flakes' \
     run nixpkgs#nixos-facter > machines/<host>/facter.json
   git add machines
   ```
   (For a new machine, also add it to `nixosConfigurations` in `flake.nix`.)
3. Build it as the next boot, then reboot into it:
   ```sh
   sudo nixos-rebuild boot --flake .#<host> --accept-flake-config \
     --option extra-experimental-features 'nix-command flakes'
   sudo reboot
   ```
   This replaces the installer's boot loader with Limine. If the machine
   still boots the old menu, pick "Limine" in the firmware's boot menu once.
4. Commit `machines/<host>/` and push it back to the desktop.

`/boot` must have room for three kernels per generation: check with
`df -h /boot`. If the EFI partition is small (under ~2 GB), lower
`boot.loader.limine.maxGenerations` in `modules/system/kernel.nix`.

### By hand from the minimal ISO

Partition with the label convention (`modules/system/disks-by-label.nix`),
EFI partition at least 2 GB:

```sh
mkfs.fat -F 32 -n boot /dev/<efi-partition>
mkfs.ext4 -L nixos /dev/<root-partition>
mount /dev/disk/by-label/nixos /mnt
mount --mkdir /dev/disk/by-label/boot /mnt/boot
git clone <this repo> /mnt/home/rmovs/Projects/NixConfig
cd /mnt/home/rmovs/Projects/NixConfig
mkdir -p machines/<host>
sudo nix run nixpkgs#nixos-facter > machines/<host>/facter.json && git add machines
sudo nixos-install --flake .#<host> --accept-flake-config   # asks for a root password
sudo nixos-enter --root /mnt -c 'passwd rmovs'              # my password (SSH is key-only)
sudo chown -R 1000:100 /mnt/home/rmovs                       # rmovs:users
```

After the first boot, either way: `sudo tailscale up`.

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
