---
name: vm-testing
description: >
  Testing changes to this NixOS config in the VM before real hardware:
  building and booting the VM headless, running commands in it, typing,
  taking screenshots, and using its simulated hardware (Wi-Fi access
  points, sound card, battery, Bluetooth, fingerprint reader). Use after
  every change to the config, and to check something visible (the bar,
  popups, Walker, themes).
---

# Testing in the VM

`.#vm` is the same configuration as every machine, plus `modules/vm.nix`.
It mounts the host's checkout at `/mnt/nixconfig` and links the live
dotfiles from there, so edits on the host show in the VM (and the other
way round).

## Build and boot

```sh
nix flake check
nix build .#nixosConfigurations.vm.config.system.build.vm -o /tmp/<scratch>/vmresult
python3 .agents/skills/vm-testing/vmctl.py start /tmp/<scratch>/vm /tmp/<scratch>/vmresult
# wait for the lock screen (~30 s; `shot` shows it), then:
python3 .agents/skills/vm-testing/vmctl.py login /tmp/<scratch>/vm   # unlocks the desktop
```

The disk image (`vm.qcow2`) keeps state between boots; delete it for a
fresh machine. Interactive instead: `nix run .#nixosConfigurations.vm.config.system.build.vm`
(a window; log in as user / test).

After the build changes, stop the VM and start it again: a running VM
keeps its old system.

## Drive it (`vmctl.py`; run it without arguments for its usage)

```sh
V=/tmp/<scratch>/vm
vmctl.py sh   $V 'hyprctl configerrors; systemctl --user --failed'
vmctl.py sh   $V 'qs ipc call status message 󰄬 hello'
vmctl.py shot $V /tmp/<scratch>/screen.png      # then look at it
vmctl.py key  $V meta_r-ret                     # Super+Enter (right Super:
                                                # meta_l- combos may not arrive)
vmctl.py keys $V 'firefox\n'
vmctl.py stop $V
```

- The first `sh` after boot logs in on the serial console; its output can
  be lost: run a harmless command first.
- The repo is shared with 9p and `cache=loose`: an edit made on the host
  can take a while to show inside the VM, and programs there get no change
  events. Edit inside the VM (`/mnt/nixconfig`) to test live reloading.
  Quickshell won't reload by itself; restart it,
  `vmctl.py sh $V 'qs kill; hyprctl dispatch "hl.dsp.exec_cmd(\"qs\")"'`.
- Walker toggles: a second Super+Space closes it.
- QEMU's monitor (`mon.sock`, used by `shot`, `key`, `keys`) takes one
  client at a time: a script that holds it open (fast screen captures
  for timing a transition: `screendump` in a loop, ~11 frames/s) must
  send its keys itself, or they arrive when it lets go.
- The VM's writable Nix store is lost at each boot but its disk keeps
  Nix's evaluation cache: after a reboot, `nix run nixpkgs#...` can fail
  with `opening file "/nix/store/...drv": No such file`. Clear it:
  `rm -rf ~/.cache/nix; echo test | sudo -S rm -rf /root/.cache/nix`.
- `sudo` in the VM: password `test` (`echo test | sudo -S ...`). That is
  the VM, not the host: no need to ask.

## Simulated hardware

| What | How |
|---|---|
| Wi-Fi | `TestNet` (WPA2, `testpass123`, no internet), `OpenCafe` (open, captive portal) |
| Sound | a card with speaker + mic, and a second virtual output |
| Battery | `test_power`: `/sys/module/test_power/parameters/` (capacity, ac_online, battery_status) |
| Bluetooth | BlueZ `btvirt` controllers |
| Fingerprint | libfprint's virtual device (`fp-virtual`) |

## Trying a variant without editing the repo

```sh
nix build --impure --expr '((builtins.getFlake (toString ./.)).nixosConfigurations.vm.extendModules { modules = [{ my.theme = "yosemite"; }]; }).config.system.build.vm'
```

## Then real hardware

Only after the VM: `./deploy.sh <user>@<address> test` from the host (see
the nixconfig-dev skill). Never pull and build on the laptop itself.
