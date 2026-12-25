# NixConfig

NixOS configuration, as a flake. Every machine runs the same configuration;
machines differ only by their own files, which stay on the machine in
`/etc/nixos` and are not in this repo: the installer's
`hardware-configuration.nix` (disks), a hardware report (`facter.json`) and
`settings.nix` (hostname and a few `my.*` choices: kernel, theme, git email)
and `local/` (anything else only that machine needs, as Nix files: see
below). A machine is built as `.#machine` with that folder
(`--override-input machine path:/etc/nixos`; `rebuild` and `deploy.sh` do
it). `vm` is a test machine, built and booted as a VM. See `AGENTS.md` for
how the repo is organised and `NOTES.md` for what's planned.

## Develop in a VM (from any Linux with Nix installed)

```sh
nix flake check                                                 # does everything evaluate?
nix run .#nixosConfigurations.vm.config.system.build.vm         # build and boot the VM
```

Log in as `user` / `test`; on the first console Hyprland starts by itself.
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
   swap, encryption all fine). Create your user, with any name and your
   real password: the config keeps both (that account becomes the
   machine's main user). Choosing "No desktop" saves time. An existing
   NixOS system works too: use your existing user.
2. On the new system, logged in as that user (not root), run the
   bootstrap script, one of these three ways (no GitHub account or login
   needed):
   ```sh
   # a) the script straight from GitHub
   curl -fsSL https://raw.githubusercontent.com/RubenMovsesyan/NixConfig/main/bootstrap.sh | bash

   # b) through Nix, nothing to download by hand
   nix --extra-experimental-features 'nix-command flakes' run --accept-flake-config github:RubenMovsesyan/NixConfig#bootstrap

   # c) from a clone (git isn't installed yet: borrow it from nixpkgs)
   nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#git \
     -c git clone https://github.com/RubenMovsesyan/NixConfig ~/.local/share/nixconfig
   ~/.local/share/nixconfig/bootstrap.sh
   ```
   a) and b) clone the repo to `~/.local/share/nixconfig` themselves (the
   config expects it there: live dotfiles and agent skills link into it;
   `$NIXCONFIG` holds the path). Pushing from the clone goes over SSH: the
   script makes a key if needed and shows it, to add on GitHub once.
   (`--accept-flake-config` uses the repo's binary caches without asking.)
   It writes the account's name to the machine's settings (`my.user.name`)
   and asks for your full name (git, the account's description).

   SSH works right away with your user's password (no root login). To log
   in with a key instead, add the public key to that machine's
   `~/.ssh/authorized_keys`: no rebuild needed.
   `bootstrap.sh` asks for the machine's name and its choices (default
   kernel, theme, git email), writes them to `/etc/nixos/settings.nix`,
   writes a hardware report next to the installer's files
   (`/etc/nixos/facter.json`), and builds the config as the next boot.
   Then `sudo reboot`: it boots to a splash and then the login screen
   (your password; the consoles, Ctrl+Alt+F2..., still take a text login).
3. Limine replaces the installer's boot loader. If the old system still
   boots, the firmware tries other entries first: `sudo efibootmgr` (from
   `nix shell nixpkgs#efibootmgr`) shows them; put Limine's number first
   with `sudo efibootmgr -o <limine>,<the others...>`.
4. Monitors: every screen gets its best mode and an automatic scale. To
   change that (resolution, scale, rotation, arrangement), open "Displays"
   from the launcher or the display popup's "Display settings…" button:
   Apply, then Keep within 15 s (otherwise it goes back). Kept settings are
   saved in `~/.local/state/hypr/monitors.lua` (this machine only, never
   touched by Nix or the repo).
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
git clone https://github.com/RubenMovsesyan/NixConfig /mnt/home/<user>/.local/share/nixconfig
cd /mnt/home/<user>/.local/share/nixconfig
sudo mkdir -p /mnt/etc/nixos
echo '{ networking.hostName = "<host>"; my.user.name = "<user>"; }' | sudo tee /mnt/etc/nixos/settings.nix
sudo nix run nixpkgs#nixos-facter -- -o /mnt/etc/nixos/facter.json
sudo nixos-install --flake .#machine --override-input machine path:/mnt/etc/nixos \
  --accept-flake-config                                     # asks for a root password
sudo nixos-enter --root /mnt -c 'passwd <user>'             # the user's password
sudo chown -R 1000:100 /mnt/home/<user>                      # <user>:users (the first user is 1000)
```

After the first boot, either way: `sudo tailscale up`.

## Update a running machine

The config is checked out at `~/.local/share/nixconfig` (`cd $NIXCONFIG`).

```sh
nix flake update                             # newer versions of everything (commit flake.lock)
nix flake update claude-code                 # or just one input
update-agents                                # newer Claude Code + Codex: update, rebuild, commit flake.lock
rebuild                                      # build and activate (this repo + /etc/nixos)
rebuild test                                 # activate, but don't make it the boot default
rebuild --pull                               # get the newest config from GitHub first, then rebuild
                                             # (how a change made on another machine gets here)
nixconfig-update                             # whatever is out of date: pull, rebuild, push
nixconfig-status                             # what is out of date (asks GitHub)
sudo nixos-rebuild switch --rollback         # back to the previous generation
```

Every machine reminds you when its config is out of date: behind GitHub,
not rebuilt since the checkout changed, or with commits not pushed. A new
shell shows a refresh arrow with the commits (from a check it runs in the
background, at most every 15 minutes); on NixOS an icon by the clock does
too (checked hourly, one notification per new set of commits), and
clicking it runs `nixconfig-update` in a floating terminal.

This machine's own settings (hostname, kernel, theme, git email) are in
`/etc/nixos/settings.nix`: edit with sudo, then `rebuild`.

Anything else only this machine needs (extra drives, a NAS, a service, a
package, overriding a shared default) goes in `/etc/nixos/local/` (also
`~/.nixos-local`): every `*.nix` file there is a NixOS module of this
machine, every `home/*.nix` a Home Manager one. It's yours (no sudo to
edit) and a git repo of its own: `rebuild` commits what changed before
building (`nixos-local log` for the history). Never put secrets there:
every build copies `/etc/nixos` into the world-readable Nix store; keep
them in `/var/lib/secrets/` and point to the file. Examples: the
`machine-local` skill (`agents/skills/machine-local/SKILL.md`).

## Agent skills

The system comes with skills for coding agents (Claude Code, Codex): how
this machine is built and changed, software, the desktop, the bar's
commands, themes, diagnosing problems, projects. They are in
`agents/skills/`, linked live into `~/.agents/skills` and
`~/.claude/skills` with a few files generated at each rebuild (the `my.*`
options, the current theme, the bar's IPC commands). Agents may do
anything there except sudo, which they ask for. Skills for working on
this repo itself are in `.agents/skills/`. My own permanent skills, not about
this system, are in `agents/personal/skills/`, linked on every machine.

Skills and plugins from other repos are chosen per machine:
`my.skills.repos` in `~/.nixos-local/home/skills.nix` (options:
`home/skills.nix`), then `rebuild`. Drafts live in `~/SkillSandbox`.

```sh
skills                             # every skill and where it comes from
skills update                      # what's new in the repos; asks, then pulls
skills new <name>                  # start a draft
skills promote <name> permanent    # finished: into this repo (or a skill repo)
```

`rtk` (shorter command output for agents) is installed everywhere; hook it
into the agents once per machine: `rtk init -g`, `rtk init -g --codex`.

## Deploy from another computer

Build machines here and switch them over SSH, without pulling or
building on the machine (it updates the machine's repo copy too, for live
dotfiles; only committed work is sent):

```sh
./deploy.sh <user>@<address>         # fetch its /etc/nixos, build, copy, switch
./deploy.sh <user>@<address> test    # try it; reboot = old one
./deploy.sh a@one b@two c@three       # several; another distro gets Home Manager
```

The machine needs this config once already (for `trusted-users`) and SSH
with my key. A machine that isn't NixOS gets my Home Manager setup
(switch only, no sudo). Works from any Linux with Nix, not only NixOS.

## New project environment

```sh
nix flake init -t $NIXCONFIG#cpp   # or #python, #rust
direnv allow
```

## The Mac (Home Manager only)

On macOS this repo manages only my user's dotfiles, the tools they
configure (zsh, starship, tmux, Neovim, fzf, yazi, ...) and project
environments; the theme comes from the same `my.theme` (Stylix).
Everything else is installed with Homebrew (`brew install`), including
Claude Code, Codex, Ghostty and AeroSpace (their config is here).

```sh
# once: install Nix (Determinate Systems installer), then
nix run --accept-flake-config github:RubenMovsesyan/NixConfig#bootstrap
# afterwards
rebuild                  # home-manager switch with this Mac's own files
rebuild build            # build only
home-manager generations # older generations (activate one to go back)
```

On a Mac that had other dotfiles, bootstrap moves the old files Home
Manager can't (chezmoi links, `~/.tmux.conf`, Ghostty's
`config.ghostty`) aside as `*.hm-backup`, and offers to uninstall
Homebrew's copies of the tools Nix now provides. Afterwards: quit every
terminal (and Claude Code) so new ones get the new shell.

The Mac's own settings (full name, theme, git email) are in
`~/.config/nixconfig-machine/settings.nix`; its own Home Manager modules
in `~/.config/nixconfig-machine/local/home/*.nix` (`~/.nixos-local`).
No sudo for any of it. Project templates work on both
(`nix flake init -t $NIXCONFIG#rust`).

## Other Linux distros (Home Manager only)

On a Linux that isn't NixOS (the work Ubuntu servers, shared with other
users), this repo manages only my home: the same shell, tools and project
environments as everywhere else, from Nix. The distro, apt and its
packages stay as they are, for everyone; other users and their GNOME
sessions see no change. In my sessions Nix's programs come first on PATH
and the distro's after; bash stays my login shell and hands over to Nix's
zsh (`NIXCONFIG_BASH=1 bash -l` for plain bash once).

```sh
# once (installs Nix multi-user if it's missing; asks everything first)
curl -fsSL https://raw.githubusercontent.com/RubenMovsesyan/NixConfig/main/bootstrap.sh | bash
# afterwards, on the machine
rebuild                  # or rebuild --pull
# or from the desktop, for several at once (built here, copied over SSH)
./deploy.sh me@server1 me@server2 me@server3 me@server4
```

The machine's own settings are in `~/.config/nixconfig-machine/settings.nix`
(full name, theme, git email, `my.desktop.enable`); my own additions for
that machine in `~/.nixos-local/home/*.nix` (its `local/` folder).

Programs installed outside Nix (Devin's installer, a work tool) are on
PATH only if listed by their full path in `my.programs`; only those, not
the rest of their folder (`~/.local/bin` isn't on PATH). They come after
Nix's, as links, so an update in place needs no rebuild. In
`~/.nixos-local/home/programs.nix` (any machine, NixOS too):

```nix
{ my.programs = [ "~/.local/bin/devin" "/opt/tools/bin/sometool" ]; }
```

Bootstrap lists the programs your old PATH had (from the old shell files
and `~/.local/bin`), offers to keep them and writes that file; the old files themselves stay
next to the new ones as `*.hm-backup`. The same works on the Mac. Terminal only for now:
`my.desktop.enable` is recorded but the desktop isn't built for other
distros yet.

## The carry-in shell

My shell on a machine that isn't set up (a shared account, a borrowed
machine), for as long as it runs. It needs only Nix:

```sh
nix run --accept-flake-config github:RubenMovsesyan/NixConfig#shell
nix run github:RubenMovsesyan/NixConfig#shell -- -c 'command'
```

Its dotfiles live in a home of its own (`~/.cache/nixconfig-shell/home`,
`NIXCONFIG_SHELL_HOME` to move it); the real home isn't changed, only its
`~/.ssh` is used. Exit to leave it. `rebuild` doesn't work inside it.
