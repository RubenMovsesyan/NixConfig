# NixConfig

NixOS configuration, as a flake. Every machine runs the same configuration;
machines differ only by name, their generated files in `machines/<host>/` and a
few `my.*` options. Each one can also be built and booted as a VM. See `AGENTS.md` for
how the repo is organised and `NOTES.md` for what's planned.

Machines: every folder in `machines/` (created by `bootstrap.sh`), plus `vm`
for testing. Nothing to add by hand.

## Develop in a VM (from any Linux with Nix installed)

```sh
nix flake check                                                 # does everything evaluate?
nix run .#nixosConfigurations.vm.config.system.build.vm         # build and boot the VM
```

Log in as `rmovs` / `test`; on the first console Hyprland starts by itself.
The repo is mounted in the VM at `/mnt/nixconfig`, so config files linked live
(home/config) can be edited from inside the VM. The VM's disk is
`vm.qcow2` in this folder; delete it to start from a clean disk.

The VM has simulated Wi-Fi for testing the bar's network widget: networks
`TestNet` (password `testpass123`, no internet) and `OpenCafe` (open, a fake
captive portal). And simulated Bluetooth: virtual controllers "Test Headset"
and "Test Mouse" (one of the three becomes the VM's own Bluetooth, so one of
them doesn't show up as a device). For the audio widget it has a sound card
(speaker + mic, playing into nothing) and a second output, "Test Speakers".
For fingerprints (lock screen, Fingerprints dialog), a simulated reader
that needs 5 touches to enroll: `sudo fp-virtual SCAN finger1` is a touch
with finger "finger1" (a test matches when it's the name that was
enrolled), `sudo fp-virtual RETRY 2` a "not centered" touch.
For the power widget, a fake battery and chargers (the kernel's
`test_power`): change them with e.g.
`echo 15 | sudo tee /sys/module/test_power/parameters/battery_capacity`
(also `ac_online`, `usb_online`: on/off, `battery_status`: charging /
discharging). Quickshell started from the serial console can't change the
power profile (it isn't in the desktop session): start it from Hyprland
(`hyprctl dispatch 'hl.dsp.exec_cmd("qs")'`).
The shared folder doesn't pass file-change events, and the VM may keep old
copies of the files: after editing on the host, run
`sudo sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'; qs kill; qs -d` in
the VM to reload Quickshell.

## Install on a new machine

Requires a UEFI machine (check the firmware settings: UEFI, not Legacy/CSM;
Secure Boot off).

### Normal install, then switch to this config (easiest)

1. Install NixOS with the **graphical installer**, any partitioning (ext4,
   swap, encryption all fine). Create the user **`rmovs`** with my real
   password: the config keeps it. Choosing "No desktop" saves time.
2. On the new system, get this repo and run the bootstrap script:
   ```sh
   # The repo is private: log in to GitHub (follow the prompts), then clone.
   nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#gh nixpkgs#git
   gh auth login
   gh repo clone RubenMovsesyan/NixConfig ~/Projects/NixConfig
   ~/Projects/NixConfig/bootstrap.sh
   sudo reboot
   ```
   `bootstrap.sh` asks for the machine's name and its per-machine choices
   (default kernel, theme, ...), records its generated files and the answers in
   `machines/<name>/` (which makes it a machine of this config), and builds
   the config as the next boot.
3. Limine replaces the installer's boot loader. If the old system still
   boots, the firmware tries other entries first: `sudo efibootmgr` (from
   `nix shell nixpkgs#efibootmgr`) shows them; put Limine's number first
   with `sudo efibootmgr -o <limine>,<the others...>`.
4. After the reboot: commit `machines/<hostname>/` and `git push`.
5. If it has a fingerprint reader: open "Fingerprints" from the launcher
   (Super+Space) and add a finger; then a touch unlocks the lock screen.

### By hand from the minimal ISO

Partition with the label convention (`modules/system/disks-by-label.nix`),
EFI partition at least 2 GB:

```sh
mkfs.fat -F 32 -n boot /dev/<efi-partition>
mkfs.ext4 -L nixos /dev/<root-partition>
mount /dev/disk/by-label/nixos /mnt
mount --mkdir /dev/disk/by-label/boot /mnt/boot
git clone https://github.com/RubenMovsesyan/NixConfig /mnt/home/rmovs/Projects/NixConfig  # private: needs `gh auth login` first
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

## Deploy from another computer

Build a machine's system here and switch it over SSH, without pulling or
building on the machine (it updates the machine's repo copy too, for live
dotfiles; only committed work is sent):

```sh
./deploy.sh rmlaptop rmovs@<address>          # build, copy, switch
./deploy.sh rmlaptop rmovs@<address> test     # try it; reboot = old one
```

The machine needs this config once already (for `trusted-users`) and SSH
with my key. Works from any Linux with Nix, not only NixOS.

## New project environment

```sh
nix flake init -t ~/Projects/NixConfig#cpp   # or #python, #rust
direnv allow
```
