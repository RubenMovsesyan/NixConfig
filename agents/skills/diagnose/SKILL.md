---
name: diagnose
description: >
  Finding out why something on this NixOS machine is broken or slow: a
  failed rebuild or Nix error, a service that won't start, a program that
  crashed, no sound, no Wi-Fi or Bluetooth, a monitor or GPU problem,
  battery, suspend or lid trouble, a full disk, high CPU or memory. Use
  before changing anything to fix a problem: gather evidence first, then
  fix it in the config (nixos-system skill).
---

# Diagnosing problems

Look first, change second. Most logs and state need no sudo; ask before
anything that does (`journalctl` of other users' units sometimes, `dmesg`
on some setups, system `systemctl restart`).

## Start here

```sh
systemctl --failed ; systemctl --user --failed
journalctl -b -p warning --no-pager | tail -50        # this boot, warnings+
journalctl --user -b -u <unit> --no-pager | tail -50
coredumpctl list --since today ; coredumpctl info <pid>
nixos-version ; readlink /run/current-system
nixos-rebuild list-generations | head                 # what changed lately
git -C "$NIXCONFIG" log --oneline -10                 # the config's last changes
```

Something broke right after a rebuild: compare with the previous
generation (`nix store diff-closures /nix/var/nix/profiles/system-<N>-link
/run/current-system`) and read the last commits. Rolling back is the
fastest fix (nixos-system skill, applying.md); ask first.

## Nix and rebuild errors

- Read the **first** `error:`; add `--show-trace` for where it comes from.
- `attribute '<x>' missing`: a package or option name changed; check
  `nix search nixpkgs <x>` or search.nixos.org for the release in
  `flake.lock` (26.11).
- `path '...' does not exist` / a new file not found: `git add` it (a
  flake only sees tracked files).
- `The option ... does not exist`: a misspelt option or the module that
  declares it isn't imported (`modules/default.nix`, `home/default.nix`).
- `conflicting definition values`: set in two places; `lib.mkForce` only
  if overriding is really meant.
- Hash mismatch / download failure: network or an upstream change; retry,
  then check the URL.
- Out of space: `df -h /` and `du -sh /nix/store`; `nix-collect-garbage`
  frees unreferenced paths (old generations only with `-d` and the
  user's OK).

## By area

| Area | Look at |
|---|---|
| Desktop session | `hyprctl configerrors`, `$XDG_RUNTIME_DIR/hypr/*/hyprland.log` |
| Bar (Quickshell) | `qs log` |
| Launcher | `systemctl --user status walker`; its backend `elephant` is started by Hyprland (`pgrep -a elephant`) |
| Wallpaper | `systemctl --user status wallpaper` |
| Sound | `wpctl status`, `systemctl --user status pipewire wireplumber`, `journalctl --user -b -u wireplumber` |
| Wi-Fi / network | `nmcli general`, `nmcli device`, `nmcli connection show --active`, `journalctl -b -u NetworkManager`, `ip -br a`, `cat /etc/resolv.conf` |
| Bluetooth | `bluetoothctl show`, `bluetoothctl devices`, `rfkill list`, `journalctl -b -u bluetooth` |
| GPU | `lspci -k \| grep -A3 -E 'VGA\|3D'`, `nvidia-smi` (NVIDIA), `journalctl -b -k \| grep -iE 'drm\|nvidia\|amdgpu\|i915'` |
| Power, battery, lid | `upower -d`, `powerprofilesctl`, `journalctl -b -u systemd-logind`, `cat /sys/power/mem_sleep` |
| Fingerprint | `fprintd-list $USER`, `journalctl -b -u fprintd` |
| Disks | `lsblk -f`, `df -h`, `udisksctl status`, `journalctl -b -k \| grep -i -E 'ata\|nvme\|usb'` |
| Load | `btop`, `systemd-cgtop`, `ps -eo pid,comm,%cpu,%mem --sort=-%cpu \| head` |
| Kernel messages | `journalctl -b -k -p warning` |

Hardware facts: `/etc/nixos/facter.json` (the hardware report, readable
with `jq`), `lspci -nnk`, `lsusb`.

## A crash

`coredumpctl info <pid or name>` gives the signal and a backtrace when
symbols exist; `coredumpctl debug <name>` opens gdb (via
`nix shell nixpkgs#gdb` if gdb is missing). Note the package's version
(`readlink -f $(which <prog>)`) when reporting upstream.

## Reporting back

Tell the user what you found (the log lines that matter, quoted), the
likely cause, and the fix you propose with the file it changes. Apply
config fixes the normal way; sudo steps need their OK.
