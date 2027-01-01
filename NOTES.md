# What I want from this NixOS setup

The running list of features, collected while exploring. Once it is complete
we build it in one go and test it in the VM.

Status:
- **decided** = build it
- **proposed** = planned design, confirm when building
- **open** = still to settle before or during the build
- **soon** / **later** / **not now** = not part of the first build
- **dropped** = decided against

## First build (2026-12-15)

Everything marked **decided** below is built. Things that turned out
differently from the plan, or still need doing:

- codex comes from `numtide/llm-agents.nix` (has a binary cache), not
  `rbright/nix-codex` (compiles codex from source on every update).
- **built** (2026-12-18): `update-agents` (home/bin): newer Claude Code and
  Codex in one step: updates the claude-code and llm-agents inputs, shows
  old -> new versions, rebuilds, commits flake.lock only if that worked
  (else puts it back); not pushed. Not mise: a second copy outside Nix,
  plus Node for everyone.
- Rule for project flakes: follow our nixpkgs **unless** the flake has a
  binary cache; following ours makes its cache miss (claude, codex don't
  follow; Zen, herdr do).
- The binary caches also live in `flake.nix` (`nixConfig`), so installs
  offer to use them. **todo**: on the Arch machine, add them to
  `/etc/nix/nix.conf` (or make my user a trusted user), or every codex update
  compiles there.
- Themes: see Theming. Wallpapers: one per theme, in the repo (the old
  dotfiles had 64 MB of them; the four chosen are 20 MB).
- Dropped scripts: `dotfiles-sync.sh` (no auto-commit), `package-menu*`
  (Arch), `theme.sh`/`theme-walker`, `switch-term*` (foot only).
- Wi-Fi TUI: `nmtui` instead of impala (impala needs iwd, we use
  NetworkManager), in the binding and the waybar click. **decided**: no
  impala; system controls (Wi-Fi, Bluetooth, audio) move to Quickshell later.
- `zsh-bat` isn't in nixpkgs: replaced by an alias (`cat` = bat).
- Zen's command is `zen-beta`; the picture-in-picture rule matches class
  `zen.*` (zen or zen-beta).
- VM tested 2026-12-15: boots with no failed services; Hyprland, waybar
  (dune theme) and foot start on tty1; repo share writable; `dotfiles`
  edit/revert works; claude/codex/herdr/zen present; no global compilers.
- **not yet**: secrets (sops-nix is in, no secrets until the laptop install),
  the custom greeter, Limine's look.

- **superseded** (2026-12-17, see "Public repo, private machines"): the
  `machines/<host>/` folders below are gone; each machine keeps its files in
  its own `/etc/nixos`, and the repo is public.
- **decided** (2026-12-15): "install NixOS normally, then switch to this config"
  works: each machine may have the installer's generated
  `machines/<host>/hardware-configuration.nix` (disks by UUID, swap,
  encryption), used instead of the label convention; facter reports moved to
  `machines/<host>/facter.json`. Limine follows the EFI partition to `/boot`
  or `/boot/efi`. NetworkManager owns DHCP (`networking.useDHCP = false`).
  **todo** on the first real install: check the EFI partition has room for
  three kernels per generation (`df -h /boot`).

- **decided** (2026-12-15): setup should be one command. Every folder in
  `machines/` is a machine automatically (no list to edit; `vm` is the test
  machine). `bootstrap.sh <hostname>` on a fresh install writes the folder
  (installer hardware file + facter report) and builds the config.
  Limine keeps 5 generations: the graphical installer's EFI partition is
  1 GB (seen on the laptop).
- **decided** (2026-12-15): the repo lives at github.com/RubenMovsesyan/NixConfig
  (private). Each machine commits and pushes its own `machines/<host>/`.
- **decided** (2026-12-15): per-machine choices live in
  `machines/<host>/settings.nix` (optional), not in `flake.nix`.
  `bootstrap.sh` asks for them (machine name, default kernel so far) and
  writes them there; every future per-machine choice becomes a question
  (rule in AGENTS.md). First real install (rmlaptop) worked; Limine's firmware entry was
  created but placed last in BootOrder, behind old Fedora/Windows entries:
  fixed by hand with `efibootmgr -o`. **todo**: if this repeats on other
  machines, install Limine at the fallback path (efiInstallAsRemovable).
- **decided** (2026-12-15), after the first laptop test: the copied
  scripts failed because of `#!/bin/bash` / `#!/bin/zsh` (NixOS only has
  /bin/sh): now `#!/usr/bin/env ...`. Dead bindings to removed scripts
  (theme-walker, package-menu-walker, switch-term-walker) removed.
  Added for the configs: wtype + elephant symbols/unicode config (walker
  types emojis), libqalculate (walker calculator), psmisc (nightlight),
  chromium + file (webapp-create), ffmpeg/imagemagick/parted (zsh fns),
  yazi previews (ffmpegthumbnailer, poppler, 7-Zip, mediainfo, exiftool).
  Clipboard history: walker's clipboard provider on Super+Shift+V; Enter
  pastes the item into the window you were in (home/bin/clipboard-paste,
  elephant's clipboard command; built 2026-12-18) (cliphist stays
  installed, unused). Walker hides btop and foot's client/server entries;
  the power menu is a small centred box. foot: Shift+Insert / Ctrl+Insert
  are the clipboard, like every other app (Super+V / Super+C send them). Cursor: Adwaita instead of Hyprland's default.
  Lock screen: hyprlock (see "Lock screen" under Desktop). Idle is
  Quickshell's (see Power widget); hypridle only locks before sleep.
- **decided** (2026-12-15): direnv is silent; our own one-line message
  (`home/config/zsh/direnv`, live) shows the project and its devShell's
  packages on load/reload, and a dim line on leaving. Errors still show.
- **decided** (2026-12-15): no evaluation warnings. JACK apps use the
  `pw-jack` wrapper (services.pipewire.jack.enable is deprecated);
  home.pointerCursor.enable set explicitly; herdr follows our newer
  rust-overlay input (its pinned one used the deprecated stdenv.isLinux).
  **todo**: drop that rust-overlay input once herdr updates its lock.
- Hyprland 0.57 with a Lua config: `hyprctl dispatch` takes a Lua dispatcher
  (`hyprctl dispatch 'hl.dsp.exit()'`), not the old `dispatch exit`. Fixed
  in power-menu-walker (logout) and launch-tui.sh (focus).
- Key repeat like Omarchy: `repeat_delay = 250`, `repeat_rate = 40`
  (`home/config/hypr/input.lua`).
- VM fix: `efiSysMountPoint` (picked from the filesystems in kernel.nix)
  looped with the VM's own filesystems; vm.nix overrides it.
- **decided** (2026-12-16): no TUIs for audio and Bluetooth (wiremix,
  bluetui removed, with their shortcuts and bar clicks); no Wi-Fi shortcut.
  nmtui stays (part of NetworkManager; run it in a terminal), but nothing
  opens it: no shortcut, no bar click.
  These controls move to Quickshell.
- **later**: fully hands-off installs from the desktop with nixos-anywhere +
  disko (wipes and partitions the target over SSH; no installer clicks).

## System

- **decided**: one configuration for every machine; hardware handled
  generically (`modules/hardware.nix`). Machines differ only by their
  generated hardware report and the `my.*` options set for them in
  `flake.nix`. `mkHost`'s second argument stays as an escape hatch.
- **decided**: develop and test everything in a VM first, then deploy to the old
  laptop, then the main desktop.

- **decided**: settings I want to flip on and off easily become our own NixOS
  options (`my.<thing>.enable`, `my.laptop.chargeLimit`, ...), with defaults,
  overridable per machine in `flake.nix`.
- **decided**: optional app groups (virtualisation, gaming, creative, ...) are
  each a module that every machine imports, switched off by default
  (`my.<group>.enable = false`). Each app inside a group has its own switch
  too, so a machine picks exactly what it wants, e.g.:
  `my.virtualisation = { enable = true; podman = true; waydroid = false; };`
- **later**: expose some of those toggles in the desktop UI (Quickshell), when we
  get to the desktop.

### Public repo, private machines (decided 2026-12-17)
- **done** (2026-12-18): the repo is public (history scanned first: only
  the noreply address; the one leftover is an old SSH public key, harmless).
  Not recreated, so GitHub may still serve pre-rewrite commits to anyone
  who has their exact ids.
- **decided**: the repo goes public; what identifies my devices stays on
  them. Settings fall in four kinds:
  - shared (the repo): apps, bindings, Hyprland, the bar, themes;
  - detected from the hardware: GPU drivers, battery, lid, fingerprint;
  - chosen once per machine: hostname, kernel, theme, git email, groups:
    `/etc/nixos/settings.nix`, asked by bootstrap.sh;
  - runtime state, changed from the UI, never in Nix: audio devices and
    volumes (WirePlumber), monitor layout and scale, Wi-Fi, Bluetooth,
    fingerprints, idle/lid/power choices (Quickshell's json files).
- **decided**: each machine keeps its own files in `/etc/nixos`
  (hardware-configuration.nix from the installer, facter.json,
  settings.nix). The repo builds `.#machine` from them
  (`--override-input machine path:/etc/nixos`): `rebuild` on the machine,
  `deploy.sh` from another one (it fetches the folder over SSH first). No
  copy anywhere else: a lost machine's files are regenerated by the
  installer and bootstrap.sh.
- **decided**: monitors: the config only has a fallback (each screen at its
  best mode, automatic scale); a machine's own rules are written by the
  Displays popup to `~/.local/state/hypr/monitors.lua`, not in the repo
  (see "Display settings popup").
- **decided**: the git email is a machine setting (`my.git.email`, asked by
  bootstrap.sh), not in the repo. Commits to this repo use GitHub's
  noreply address.
- **decided**: the history is rewritten before going public: machines/,
  the email, the laptop's address and monitor serials removed.
- **decided**: install with no GitHub login: `curl ... | bash` or
  `nix run github:RubenMovsesyan/NixConfig#bootstrap`; bootstrap.sh clones
  the repo itself.

## System foundation

### Boot & kernel
- **decided**: three kernels on every machine, each its own boot entry: LTS
  (6.18), latest (7.3.8) and zen (7.3.8) (versions as of 2026-12-15).
  - How: one is the system's main kernel, the other two are NixOS
    *specialisations* (variants of the same system that differ only in the
    kernel). In Limine every generation becomes a submenu: its main entry,
    then one entry per variant.
  - Which kernel boots by default is an option (`my.kernel.default`, default
    `"lts"`), overridable per machine. Limine boots the newest generation's
    main entry unless I pick another.
  - Cost: three builds per change (incl. the NVIDIA driver for each kernel)
    and three kernels per generation in `/boot`.
- **decided**: Limine as boot loader (replaces systemd-boot). **open**: look,
  timeout, menu layout. To settle when we play with the UI.
  - Keep `/boot` from filling up: cap the generations listed
    (`boot.loader.limine.maxGenerations`, ~10) and make the EFI partition
    at least 2 GB at install time.
- **superseded** (2026-12-18, see "Startup experience"): boot splash.

### Startup experience (built 2026-12-18)
One look from power-on to the desktop: the theme's wallpaper, blurred.
- **decided**: a blurred copy of the theme's wallpaper, made at build time
  (follows the theme), is the background of Limine, the boot splash, the
  greeter and the lock screen (hyprlock).
- **decided**: Limine's menu shows for 2 s (other kernels and generations
  stay one key press away).
- **decided**: no boot text: a quiet kernel/systemd and a Plymouth splash
  showing the blurred wallpaper and witty loading lines that change every
  couple of seconds (our own, in the style of SimCity's "Reticulating
  splines"; one text file, also used by the session loading screen).
- **decided**: a graphical greeter instead of the text login on tty1:
  greetd running a Quickshell greeter that looks like hyprlock (clock,
  password field on the blurred wallpaper). The login password unlocks the
  keyring (greetd's PAM). Password only (a fingerprint can't unlock the
  keyring).
- **decided** (2026-12-18, after trying it: splash -> black -> greeter and
  greeter -> black -> desktop weren't seamless): one Hyprland from boot.
  At boot greetd starts the user's desktop without a password and
  Quickshell locks it at once with the login screen's look (a real
  Wayland session lock); the password unlocks it and the keyring, and it
  fades to the desktop. The greeter stays for logins after logging out.
  Trade-off: the session (autostart, services) starts before the
  password; key bindings are off until the lock is up, and if Quickshell
  fails, hyprlock locks after 10 s. With no disk encryption this gives
  nothing away (physical access is already enough to get in).
- **decided**: after login, Hyprland starts with Quickshell showing a
  full-screen loading layer (blurred wallpaper + the witty lines) that
  fades out to the sharp wallpaper and the bar once the session is up.
- Inspiration for the lines: SimCity 2000's loading messages and lists of
  joke loading messages; ours are written for this system (Nix jokes).
- **built**: modules/desktop/startup.nix (picture, Limine, Plymouth theme,
  greetd + its Hyprland), modules/desktop/greeter/shell.qml (the greeter),
  home/config/quickshell/startup/ (lines.txt, StartupCover.qml: the boot
  lock and the cover). The cover starts the wallpaper service once it's on
  screen (no sharp flash first). Logs: `journalctl -t greeter`,
  `journalctl -t desktop` (as root: the session's lines are in the system
  journal).
- **built**, the seamless handover (each piece removed a visible gap,
  measured in the VM at ~11 frames/s):
  - Plymouth "deactivate" when greetd starts (stops drawing, picture
    stays), "quit --retain-splash" 5 s later (plymouth-quit after greetd;
    greetd Type=simple, as "idle" would wait for it).
  - greetd patched to put the VT in graphics mode, not text mode, before a
    session (text mode showed the empty console for ~0.6 s).
  - Hyprland: background = the blurred picture's average colour (a file
    made at build time, read by the Lua config), swaybg with the blurred
    picture as the first thing in autostart, the "monitorAdded" zoom
    animation off.
  - The cover fades as one layer (layer.enabled), or the dark background
    colour shows through halfway.
  - `gnome-keyring-daemon --start` in start-desktop: the daemon PAM starts
    without a password (boot login) can't unlock or create the login
    keyring until it's told to finish starting.
  - Left: ~0.3 s black while Hyprland sets the screen mode (aquamarine
    always does a full mode set; in the VM at least), and the greeter ->
    desktop path after logging out still shows ~0.8 s of console + black
    (two compositors). VM-tested: the boot, a wrong password, unlocking
    (keyring unlocked, created when missing), bindings off before the
    lock, the fade, logout -> greeter -> login. Limine's look and the
    handover on real hardware (NVIDIA on the laptop) still to check.
- **fixed** (2026-12-20): no splash on a desktop whose screen is on the
  NVIDIA card while the CPU has graphics too. Plymouth skips the firmware
  framebuffer (simpledrm) and drew on the first real driver, the CPU
  chip's (in the initrd, no screen); NVIDIA's arrives ~26 s later. Now
  `plymouth.use-simpledrm` where the hardware report puts a monitor on an
  NVIDIA card (modules/system/nvidia.nix); laptops unchanged. Not chosen:
  NVIDIA in the initrd (+70 MB of firmware per initrd, three kernels a
  generation, 1 GB /boot).
- **open** (2026-12-20): on the desktop the NVIDIA driver takes ~21 s to
  start on some boots (1 s on another); every other module load (btrfs,
  usbhid) waits behind it, so the keyboard, Wi-Fi and the SATA drives
  arrive late. No errors logged. Cold boot vs reboot is a guess; compare.
- Not needed now: CPU-optimised kernels (CachyOS). Not in nixpkgs, and may not
  boot on older CPUs; the old laptop's CPU is unknown.

### Hardware
- **decided** additions to `modules/hardware.nix`: weekly SSD trim (`fstrim`), GPU
  acceleration for Intel/AMD (`hardware.graphics`; 32-bit libraries too once
  gaming is added).
- **decided**: hardware report per machine with `nixos-facter`,
  generated by one command at install, kept in the machine's
  `/etc/nixos/facter.json` (was `machines/<host>/` until 2026-12-17). Never edited by hand. Our modules read it to decide
  things automatically (NVIDIA, exact drivers). Machines without a report
  still boot on the generic driver set.

### NVIDIA + CUDA
- **decided**: automatic. If the machine's facter report contains an NVIDIA GPU,
  enable the driver; no per-machine setting. Open kernel modules (RTX 20xx and
  newer); the driver branch follows the kernel automatically.
- **decided**: CUDA support for apps that use it (e.g. Blender), enabled per
  package, not globally (global `cudaSupport` rebuilds a huge number of
  packages). Use the community CUDA binary cache so those don't compile
  locally. The CUDA toolkit (nvcc) belongs in project environments.
- **built** (2026-12-18): which GPU draws, decided at login for both
  Hyprlands (modules/desktop/startup.nix, gpuEnv): the cards with a screen
  connected first in AQ_DRM_DEVICES (Hyprland's default is card0, on the
  desktop the CPU's Radeon 610M while the screen is on the RTX 4080
  SUPER), only when there's more than one card. When the first card is
  NVIDIA (or the only one), LIBVA_DRIVER_NAME=nvidia, NVD_BACKEND=direct,
  __GLX_VENDOR_LIBRARY_NAME=nvidia (wrong on a laptop where NVIDIA only
  helps out, so not then). Checked on the desktop: card1 (NVIDIA) first.
- **built** (2026-12-18): `hardware.nvidia.powerManagement.enable` (video
  memory saved over suspend: no garbled windows on waking) and
  nvidia-vaapi-driver (video decoding on the card).
- **later**: project templates with the CUDA toolkit and the Vulkan SDK
  (headers, validation layers, shader compiler); not wanted yet.

### Laptop
- **decided**: automatic on anything with a battery, no detection needed at
  build time: services only start when `/sys/class/power_supply/BAT*` exists,
  and lid/brightness settings do nothing on a desktop.
- **decided**: power profiles (`power-profiles-daemon`), suspend when the lid
  closes, brightness keys, touchpad, battery charge limit as an option
  (`my.laptop.chargeLimit`, default 80, overridable per machine).

### Peripherals
- **decided**: all of them: Bluetooth, printing (CUPS + network printer
  discovery), scanners (SANE + driverless network scanners), firmware updates
  (`fwupd`), game controllers, keyboard configurators (QMK/VIA device rules).

### Networking
- **decided**: NetworkManager, firewall on, Tailscale.
- **decided**: SSH server on by default, as a toggle (`my.ssh.enable`). Key
  login only: no passwords, no root login.

### Security
- **decided**: secrets management (encrypted secrets in this repo; also sets my
  real password). Tool to pick at build time: sops-nix or agenix.
- **decided**: fingerprint login (`fprintd`), works where the reader is supported.
- **not now, maybe later**: disk encryption (LUKS), and with it Secure Boot.
  Secure Boot is only worth it together with encryption (or for Windows
  dual-boot anti-cheat). Limine has its own Secure Boot support
  (`boot.loader.limine.secureBoot`); keep Microsoft's keys enrolled for the
  NVIDIA card's firmware. Note: encryption would change the install
  convention in `modules/hardware.nix`.

### Nix
- **decided**: weekly garbage collection of generations older than 30 days,
  store deduplication, `nix-ld`. No automatic updates: I update on purpose.

### Users & locale
- **decided**: time zone America/Los_Angeles, `en_US.UTF-8`, US QWERTY keyboard.

## Package versions

- **decided**: stable base, `nixos-26.11`. Everything comes from here unless
  listed otherwise.
- **built**: each of these has its own place, empty for now:
  - `modules/unstable.nix`: packages from `nixos-unstable` (input already in
    `flake.nix`; any module can use `pkgs.unstable.<name>`).
  - `modules/flake-packages.nix`: packages from a project's own flake, plus its
    binary cache. The input goes in `flake.nix`, following our nixpkgs.
- **decided** (`modules/flake-packages.nix`), each from its own flake, always
  the latest release; pick and verify each flake at build time (recent
  activity, binary cache):
  - Zen browser: not in nixpkgs. Candidate: `0xc000022070/zen-browser-flake`.
  - claude (Claude Code): candidate `sadjow/claude-code-nix` (checks for new
    releases hourly, has a binary cache).
  - codex: candidates `rbright/nix-codex`, or `numtide/llm-agents.nix`
    (packages claude and codex together).
  - herdr: the project's own flake (`herdrdev/herdr`, formerly
    `ogulcancelik/herdr`). Also in nixpkgs unstable (0.9.5 on 2026-12-15).
  - Reason: these update very often; on 2026-12-15 stable had claude 2.1.331
    and codex 0.171.0 while the latest were 2.1.346 and 0.177.3. Their
    built-in auto-updaters can't work on NixOS (packages are read-only), so
    updates come from `nix flake update <input>`.
- **decided**: nothing from unstable for now.
  - Hyprland and Quickshell: stable (26.11) has the same versions as unstable
    (Hyprland 0.57.2, Quickshell 0.3.2, checked 2026-12-15), so stable is enough.
    Quickshell talks to Hyprland over its IPC socket and isn't built against
    it, so the two don't need a matched pair from one flake.

## Global environment (available in every directory)

- **decided**: general tools and my terminal setup (shell config, navigation,
  keybindings, prompt) are global, and are the same everywhere, including
  inside project directories.
- **decided**: language toolchains (compilers, interpreters, build tools) are
  **never** installed globally: only through project environments.
- Global tools, from what is installed on the Arch machine today (to confirm):
  git, gh, lazygit, yazi, zoxide, fzf, eza, bat, fd, ripgrep, starship, tmux,
  neovim, btop, jq, git-lfs (+ git-xet, used by my git config); claude, codex
  and herdr come from their own flakes (see Package versions).
- **decided**: terminal emulator is foot (lightweight). Replaces alacritty and
  ghostty; Hyprland's `terminal` becomes foot. **later**: configure it in the VM.
- **decided**: neovim with LazyVim as it is: LazyVim installs its own plugins and
  Mason its language servers (they run thanks to `nix-ld`). Revisit (e.g.
  plugins managed by Nix) only if that breaks.
- **decided**: git config in this repo (Home Manager `programs.git`): my name and
  email, default branch `main`, the `lg` alias, git-lfs with the xet transfer
  agent, global ignore `**/.claude/settings.local.json`. No commit signing.
  No auto-commit timer.
- **decided**: zsh is my login shell (`programs.zsh.enable` +
  `users.users.rmovs.shell = pkgs.zsh`). bash stays installed as a fallback
  (NixOS always includes it, so nothing extra is needed).
- **decided**: Home Manager manages dotfiles (shell, git, starship, yazi, ...),
  as a NixOS module (one rebuild does system + dotfiles), input pinned to
  `release-26.11`. Configs without a Home Manager module are kept as plain
  files in this repo and linked into place.

## Experimenting (sandbox mode)

- **decided (requirement)**: managed configs are read-only by default, but I can
  temporarily make any of them editable, experiment freely, then either
  **save** (into this repo, ready to commit and rebuild) or **revert** (back to
  the managed version).
- **proposed** (confirm when we build): a small command, packaged in this repo:
  - `dotfiles edit <file>`: swap the read-only link for a writable copy,
    remembering the original.
  - `dotfiles save <file>`: copy the edited file into the repo's
    `dotfiles/`, then restore the link. For a plain-file config that is the
    whole change; for a config Home Manager generates from Nix options, the
    saved file is a draft to turn into options (or to keep as a plain file).
  - `dotfiles revert <file>`: throw the copy away, restore the link.
  - `dotfiles status`: list files currently unlocked (a rebuild would
    otherwise fail on them, because Home Manager won't overwrite them).
- System-level experiments need nothing extra:
  - `nixos-rebuild test`: activate a change now without making it the boot
    default; a reboot or a switch back reverts it.
  - the VM, for anything risky.
- **open**: a throwaway config folder for an app (`XDG_CONFIG_HOME` pointing at
  a temp copy), for trying out a config without touching the real one.

## Desktop

- **decided**: Hyprland + Quickshell, looking and behaving close to Omarchy,
  building on my previous dotfiles (see below). Everything else in the desktop
  session is in, to be revisited when we build: lock screen, idle/screen-off,
  notifications, OSD, screenshots, clipboard, wallpaper, launcher,
  xdg-desktop-portal, polkit agent.
- **superseded** (2026-12-18, see "Startup experience": greetd + a
  Quickshell greeter): text login, zsh starting Hyprland on tty1.
- **done** (2026-12-18): my own greeter. Plan: run it under greetd (which makes the greeter
  swappable), as a script or a Quickshell greeter matching the desktop. Other
  options considered: greetd + tuigreet, ly.
- **later**: how Hyprland starts (uwsm, which runs it as a systemd session).
- **decided** (2026-12-17): stay on Quickshell. Measured on the laptop: ~0%
  CPU idle, ~160 MB memory (mostly Qt itself); it only looks heavy in the
  VM, which has no GPU (software rendering). Alternatives looked at:
  Waybar + SwayNC + Walker menus (lighter, loses our panels), AGS/Astal,
  Ignis/Fabric, Eww, Ironbar.
  **later, a project of its own**: write our own shell (bar, panels,
  notifications) instead of Quickshell, to have it lighter and fully ours.

### Quickshell widgets (next)

Quickshell: a toolkit for writing my own shell (bars, widgets, popups,
notifications, OSD, lock screen) in QML, Qt's declarative UI language, with
JavaScript for logic. Reloads on save.

- **already there**: Quickshell 0.3.2 installed (`home/desktop.nix`); stable =
  unstable, so no unstable/flake needed for now. Its modules cover the
  widgets, and the services behind them already run:
  `Quickshell.Hyprland` (workspaces, active window, monitors), `Services.Pipewire`
  (volume), `Networking` (Wi-Fi, via NetworkManager), `Bluetooth` (BlueZ),
  `Services.UPower` (battery), `Services.Mpris` (now playing),
  `Services.SystemTray` (tray), `Services.Notifications` (replaces mako).
- **Hyprland integration**: nothing to install. Bars use the Wayland layer
  shell (Hyprland supports it); `Quickshell.Hyprland` finds Hyprland through
  `HYPRLAND_INSTANCE_SIGNATURE` when Hyprland starts Quickshell.
  - Gotcha: Hyprland 0.57 with a Lua config takes Lua after dispatch:
    `Hyprland.dispatch("hl.dsp.focus({ workspace = 2 })")`, not
    `"workspace 2"` as in older examples (which silently do nothing).
  - Optional later: blur behind bars/popups via Hyprland layer rules.
- **built** (2026-12-16): the skeleton and the bar. `home/config/quickshell/`
  is linked live; `shell.qml` -> `bar/Bar.qml` (one bar per screen) with
  Workspaces, Clock, Tray (drawer: an arrow when apps are in it; hover or
  click it; right-click an app for its menu, since 2026-12-22), Bluetooth/Network/Volume/CPU/Battery
  icons, a copy of the old waybar, with a transparent background
  (`Theme.barOpacity`). Colors: `Theme.qml` reads
  `~/.local/share/my-theme/theme.json` (now generated by
  `home/theming/quickshell.nix`, see Theming). Waybar and waybar-monitor-watch.sh removed.
  qmlls on Neovim's PATH + `nvim/lua/plugins/qml.lua`. Tested in the VM:
  loads, workspaces follow Hyprland, Lua dispatch works.
  - Gotcha (Quickshell 0.3.2): it reads a file's imports only until the
    first line with a curly brace, comments included. No braces in
    comments above the imports, or `import qs.x` fails ("not installed").
  - Not copied yet: waybar's tooltips (Wi-Fi name, battery watts, ...).
- **planned skeleton** (done, kept for reference):
  1. `home/config/quickshell/` linked live to `~/.config/quickshell`;
     `shell.qml` entry point, one `.qml` file per widget.
  2. Autostart `qs` in `home/config/hypr/autostart.lua`. Waybar goes once the
     Quickshell bar replaces it, mako once Quickshell does notifications
     (only one bar / one notification daemon at a time).
  3. `qmlls` (Qt QML language server, from qt6.qtdeclarative) on Neovim's own
     PATH only (no global toolchains); Quickshell writes `.qmlls.ini`.
  4. Maybe an icon theme for app icons (tray, dock), together with Stylix.
  5. One small example widget to prove it works.
- **open**: which widgets first: bar (replacing waybar), system controls
  (Wi-Fi, Bluetooth, audio; replaces the TUI bindings and impala),
  notifications (replacing mako: done), OSD (replacing swayosd: done), launcher/menus
  (replacing walker), lock screen (hyprlock for now: done), greeter.
- **reference**: Omarchy (4.6, on the desktop) moved from waybar to its own
  Quickshell shell (`/usr/share/omarchy/shell`: `shell.qml`, `Commons/`,
  `services/`, `Ui/`, `plugins/`; ~150 QML files). Worth reading for structure
  and patterns; ours is written from scratch.

### Network widget (built 2026-12-16: all 14, to trim after testing on hardware)

- **status**: built in `home/config/quickshell/network/` (Net.qml = state +
  actions, NetworkPanel.qml = popup, NetworkRow.qml = one network, small
  controls) + `bar/NetworkIcon.qml`; BarIcon got a generic `tooltip`.
  Tested in the VM with simulated Wi-Fi: tooltip, popup, join open/saved/new
  (wrong password -> "Wrong or missing password", then right one), disconnect,
  forget, hidden network, hotspot start/stop, airplane on/off, Wi-Fi details
  + copy, no-internet mark, captive portal (button opens the browser),
  notifications, Escape / click outside closes.
  Not testable in the VM: Tailscale switch (not logged in there), wired link
  speed, Bluetooth half of airplane mode, real signal strengths.
- **learned**: notifications skip while the popup is open (mako's popup
  landed on top of it). The VM's NixOS module turns wpa_supplicant off
  (`mkVMOverride`); vm.nix overrides with priority 9.
- **changed after first look** (2026-12-16): networks moved to the bottom
  of the popup in a fixed-height box (6 rows, scrolls), so networks coming
  and going don't move anything else; rows kept between updates
  (ScriptModel) and sorted current > saved > signal bars > name, so they
  don't jump around. Tooltip redone as a card with icons (BarIcon's
  `tooltipItem`).
- **plan as built**:

A dropdown under the bar's network icon (network only for now; may become a
combined Wi-Fi/Bluetooth/audio panel later). Quickshell.Networking
(NetworkManager) does most of it; the rest via nmcli, sysfs, tailscale.

- **bar icon**: (1) tooltip: network, signal %, IP, up/down speed;
  (2) animated while connecting, warning mark when there's no internet or a
  captive portal.
- **popup**: (3) Wi-Fi on/off (shows hardware block); (4) networks sorted by
  signal, current first, lock on secured, mark on saved; scans only while
  open; (5) one click for saved/open networks, inline password for new
  secured ones; (6) failure reasons (wrong password, timeout...);
  (7) disconnect / forget; (8) wired: link speed; (9) captive portal:
  "open login page"; (10) details: IP, gateway, DNS, click to copy.
- **extras**: (11) Tailscale: on/off, state, devices with click-to-copy IPs
  (`services.tailscale.extraSetFlags = --operator=rmovs` so my user can
  toggle it); (12) join hidden network, hotspot (nmcli); (13) airplane mode
  (Wi-Fi + Bluetooth off); (14) notifications on connect / disconnect /
  captive portal (notify-send for now).
- **needs**: NetworkManager's connectivity check switched on (it asks
  nmcheck.gnome.org every few minutes; that's how "portal"/"no internet" is
  known). Keyboard focus for the password field: the popup is a layer-shell
  window with keyboard focus on demand + HyprlandFocusGrab (click outside
  closes it, Escape too).
- **VM testing**: simulated Wi-Fi in the VM (mac80211_hwsim radios + hostapd
  access points: one WPA2, one open, with DHCP), so the widget can be tried
  without hardware.

### Bluetooth widget (built 2026-12-16: features 1-8; pairing works on the laptop)

- **status**: built in `home/config/quickshell/bluetooth/` (Bt.qml = state +
  actions, BluetoothPanel.qml, BtRow.qml) + `bar/BluetoothIcon.qml`. The
  popup window and controls moved to `quickshell/ui/` (BarPopup, Label,
  Toggle, PillButton, Field, Heading, Expander), shared with the network
  widget. Tested in the VM with btvirt: hover card, on/off, search with
  countdown, pair + trust + connect in one click, rename, auto-connect
  switch, forget. Not testable there: battery, audio devices, low-battery
  mark/notification, devices that need a code.

Same shape as the network widget, with its lessons: steady order, the list
that changes (new devices) last in a fixed-height box, rows kept between
updates, hover card with icons, no notifications while the popup is open.
Quickshell.Bluetooth (BlueZ) does it all except pairing codes.

- **bar icon**: (1) hover card: on/off + each connected device with type
  icon and battery; (2) off/on/connected, pulse while connecting/pairing,
  warning mark when a device's battery is low.
- **popup**: (3) on/off switch, "blocked" note (airplane mode / key);
  (4)+(5) my devices (paired), steady order by name, connected ones
  highlighted with battery; one click connects/disconnects; menu: forget,
  auto-connect (trusted), rename; (6) "visible to other devices" switch,
  turns itself off after a few minutes; (7) new devices, last, fixed box:
  a Search button (scanning disturbs Bluetooth audio, so not automatic;
  stops by itself after 30 s); click = pair + trust + connect;
  "pairing…"/"pairing failed" (devices that need a code: bluetoothctl);
  unnamed devices hidden behind "show all".
- **extras**: (8) notifications: connected / disconnected / low battery
  (below 15%) / pairing failed.
- **system**: BlueZ `Experimental = true` (headset battery levels).
- **VM testing**: no real Bluetooth in a VM. BlueZ's virtual controllers
  (`btvirt`, built for the VM only) give two adapters that see each other:
  tests search, pair, connect, forget, not audio or battery. Real devices:
  test on the laptop.
- **later**: (10) pairing-code helper for keyboards/phones (a background
  agent that shows the code in a notification / popup).

### Power widget (built 2026-12-16: all 13, tested in the VM; on the laptop)
Click the battery icon (a power icon on machines without a battery: the
desktop) for a popup. `home/config/quickshell/power/`.
- **bar icon**: (1) hover card: %, charging or not, time to full/empty,
  power draw, profile; (2) warm below 20%, red below 10%, a mark when power
  saver or keep-awake is on.
- **popup**: (3) power profile: Saver / Balanced / Performance, with the
  reason when performance is held back; (4) battery details: time left,
  draw, health, cycles, capacity vs design; (5) charge limit 60/80/100 and
  "charge to 100% once" (goes back to the limit afterwards); (6) screen
  brightness and keyboard backlight; (7) keep awake; (8) idle settings
  (dim, lock, screen off, suspend; separate on battery / plugged in);
  (9) session buttons: lock, suspend, hibernate, log out, restart, shut
  down (confirm the last three); (10) automatic profile: one for on
  battery, one for plugged in (built 2026-12-18: defaults Balanced /
  Performance, or "Don't change"; Performance falls back to Balanced where
  there is none), applied at login and when plugged in or out; power saver
  below a % wins on battery; a profile clicked by hand holds until the
  next plug/unplug; (11) low-battery notifications at 20% and 10%; (12) battery
  graph (UPower's own history); (13) other devices' batteries.
- **decided**:
  - desktop: a power icon instead, same popup without the battery parts.
  - lock screen: hyprlock (see "Lock screen"); the Lock button and "lock
    after" idle time start it.
  - the charge limit chosen in the popup sticks across reboots
    (`my.laptop.chargeLimit` is only the default at boot until then).
  - idle handled by Quickshell (its idle monitors), not hypridle (which
    only locks before sleep).
  - hibernate: resume from the machine's swap partition (detected).
- **notes from building**: Quickshell 0.3.2's idle monitors stay off if
  switched on while being created and keep their first timeout, so Power.qml
  switches them on a second after start and off/on again when a time
  changes. A QML property can't be called `onBattery` (on + capital = a
  signal handler). VM-tested: profiles, automatic saver, low-battery
  notifications, screen off + wake, keep awake, idle times, confirmation.
  On the laptop (over SSH): charge limit writable for wheel, UPower history
  there, brightness keys through Power. Still to try by hand: the popup
  itself, keyboard light, performance, dimming, hibernate (needs a reboot
  first, for the resume device).
- **revisit (ideas later)**: lid closed with an external monitor (don't
  suspend?), what happens at critical battery (5% action). Nothing changed
  for these yet.

### Lock screen (built 2026-12-16: hyprlock, to see if it's enough)

Lock screen ≠ screensaver: a screensaver only shows something while idle
(any input dismisses it); a lock screen needs a password. We have no
screensaver; the screen turns off when idle instead.

- **decided**: try hyprlock first (simple, well tested, what Omarchy uses).
  If it turns out too limited, our own in Quickshell (WlSessionLock +
  PamContext); the triggers below stay the same, only the program changes.
  - hyprlock can't: anything clickable (media buttons, volume, restart /
    shut down from the lock screen), live data (labels re-run a command on
    a timer), notifications, animated backgrounds, sharing a design with
    the greeter.
- **built**:
  - look: blurred, darkened screenshot of the desktop; clock and date;
    password field; fingerprint prompt; at the bottom what's playing and the
    battery (`home/bin/lock-info`, plain sh). Colors and font from the
    theme: `home/theming/hyprland.nix` generates `hypr/hyprlock-theme.conf`, which the
    live `home/config/hypr/hyprlock.conf` sources.
  - fingerprint and password at the same time (hyprlock reads the reader
    itself; its PAM entry is password-only so typing doesn't wait for the
    reader). Enroll a finger with the Fingerprints dialog (below). The
    laptop's reader shows up in fprintd.
  - started by: Super+Ctrl+L, "Lock" in the power popup and in the power
    menu (Super+Escape), the "lock after" idle time (default 5 min on
    battery, 10 min plugged in, with a 5 s grace: a key press right after
    unlocks without the password), and before sleep (suspend, lid,
    hibernate).
  - before sleep: hypridle, as the NixOS user service that
    `programs.hyprlock` turns on, with only lock settings
    (`hypr/hypridle.conf`): lock on `loginctl lock-session`, lock before
    sleep and hold sleep until locked, screen on after waking.
  - if hyprlock crashes the screen stays locked (Hyprland's "lockscreen app
    died" page); `allow_session_lock_restore` lets a new hyprlock take over
    (command in `hypr/lookandfeel.lua`).
- **notes from building**: hypridle's service PATH is short (hyprctl,
  hyprlock, pidof, coreutils, systemd), and hyprlock inherits it: lock-info
  is called by full path and written in plain sh (no bash there). In the
  VM: lock/unlock, wrong password, idle lock + grace (a key; QEMU's mouse
  move didn't count), lock before suspend, media + battery lines, crash +
  restore. Not in the VM: the Super+Ctrl+L key itself (QEMU doesn't send
  the combo; the command works), fingerprint, waking from suspend (QEMU's
  display doesn't come back).

### Fingerprints dialog (built 2026-12-16)

- **decided**: a Quickshell dialog to add, test and remove fingerprints,
  opened from the launcher ("Fingerprints"). The launcher entry exists only
  on machines with a reader.
- **built** (`home/config/quickshell/fingerprint/`):
  - left and right hand, five fingers each: Add, or Test + Remove (asks
    "Sure?"); Remove all. Adding shows one dot per touch the reader needs
    and what to do next ("not centered, touch again"). Uses fprintd's own
    commands (fprintd-list/-enroll/-verify/-delete; `stdbuf -oL` so their
    output arrives line by line).
  - a normal floating window (Hyprland rule in `hypr/windows.lua`), not a
    layer like the bar popups, so the password prompt can come up on top
    of it and take the keyboard.
  - adding and removing ask for your password (fprintd's rule; each
    command asks again). Otherwise someone at your unlocked machine could
    add their own finger.
  - the launcher entry: Quickshell writes
    `~/.local/share/applications/fingerprints.desktop` at login when fprintd
    finds a reader and deletes it otherwise (Nix builds before seeing the
    hardware). Home Manager creates that folder, because elephant only
    watches folders that existed when it started.
- **polkit agent**: hyprpolkitagent 0.2.0 crashed whenever it opened its
  password window (in hyprtoolkit), on the laptop too, so nothing could ask
  for an admin password. Replaced by Soteria (`security.soteria`, a small
  GTK agent). Soteria needs XDG_SESSION_ID in systemd's user environment:
  the login shell imports it before starting Hyprland. Its service is tied
  to the desktop session (`partOf`) and no longer `wants` it: at logout it
  crashed with Hyprland, and its restart switched the session target back
  on with no desktop, which started hypridle with no Hyprland until systemd
  gave up on both (no locking and no password prompts after logging back
  in).
  - VM gotcha: after logging out and in, logind treats my serial-console
    login as the user's session, so hypridle and Soteria attach to that one
    there (not on real machines).
  - **later, maybe**: our own polkit agent in Quickshell (it has a polkit
    module), so the password prompt matches the desktop.
- **notes from building**: no String.matchAll in Quickshell's JavaScript.
  A floating window keeps the size it first opened with, so the dialog's
  size is fixed. Quickshell's 0.3.2 FloatingWindow app id is org.quickshell.
  VM-tested with libfprint's virtual reader: enroll (with a retry), test
  match / no match, unlock hyprlock with the finger, remove (cancelled
  password, then real), no reader (entry removed, walker doesn't list it,
  no fingerprint line on the lock screen).

### Notifications (decided 2026-12-16: built)

Replaces mako. Quickshell receives notifications itself
(`Quickshell.Services.Notifications`); everything about showing and sorting
them is ours. Omarchy's version (read for ideas, ours written from scratch):
stacks per app, duplicate merging, steps aside under fullscreen,
do-not-disturb, keyboard control, copy buttons for verification codes,
click focuses the sender's window, a replay of the last few as history.

- **decided** (all of 1-11, plus 12 and 13 changed):
  1. popups in our style, top-right on the monitor in use, stacked per app.
  2. buttons (actions), images, progress bars, reply from the popup.
  3. click: the app's own default action, else focus its window; copy
     buttons for verification codes, open buttons for links.
  4. the organizer: a bell icon on the bar opens a panel with the history
     grouped by app, newest first; unread count on the bell.
  5. search, and filters (all, unread, today, pinned).
  6. pin, snooze (15 min, 1 h, 3 h, tomorrow morning), clear one / an app /
     all (pinned stay).
  7. history kept across reboots for 7 days (pinned: until unpinned).
  8. per-app rules, set from the panel: show, digest, quiet (history only),
     mute (dropped); "important" gets through do-not-disturb.
  9. do-not-disturb: by hand (bell, right-click), automatically while
     something is fullscreen, while sharing the screen, on a schedule;
     afterwards one "N while quiet" card.
  10. digest: an app set to digest shows one card that counts up ("12 new")
      instead of a popup per message, and sounds at most once a minute.
  11. rules and settings saved (`~/.local/state/quickshell/notifications.json`).
  12. **our own messages** (Wi-Fi connected/disconnected, Bluetooth, battery
      low, night light, ...) are not notifications: a small pill slides out
      from under the clock on the bar to its right, stays a moment and slides
      back. Not in the history. (Critical battery stays a real notification.)
  13. **notification sounds** for every notification, set in the audio panel:
      on/off, volume, the sound for normal and for critical ones (from the
      freedesktop sound theme). No sound when a popup isn't shown (quiet,
      mute, do-not-disturb).
- **built**: `quickshell/notifications/` (Notifs: the service, history,
  rules, do-not-disturb, sounds; Popups; NotificationCard; NotificationPanel),
  `bar/BellIcon.qml`, `status/Status.qml` + the pill in `bar/Clock.qml`.
  Keys: Super+, dismisses the newest popup, Super+Shift+, all of them (they
  stay in the history), Super+Ctrl+, toggles do-not-disturb. Scripts:
  `qs ipc call status message <icon> <text>` for a pill,
  `qs ipc call notifications panel` for the panel.
- **later**: a bouncier slide for the clock pill (`bar/Clock.qml`, now
  OutCubic 320 ms; e.g. OutBack with overshoot), maybe as part of the theme
  (animation style per theme), decided together with the theme work.
- **learned**: `notify-send -i name` arrives as the *image*
  `image://icon/name`, not as the app icon. An IPC function can't be called
  `show` (`qs ipc call x show` is qs's own subcommand). While the panel is
  open no popups (they'd land behind it): the new one is in the list.
  Quickshell only takes over notifications once mako is gone (one daemon
  per session: log out and in after switching).

### Missing compared to Omarchy (listed 2026-12-16: the plan from here)

What switching this machine from Omarchy to this config would lose, most
useful first. Already covered (not listed): bar, Wi-Fi/Bluetooth/audio/power
panels, OSD, lock screen, fingerprint, notifications, night light, keep
awake, clipboard history, emoji, web apps, LocalSend, Tailscale, printing,
firmware updates, hibernate. Skipped on purpose: AI-agent tools, dictation,
dock, game launchers, package/installer menus (Nix does it), factory reset,
per-laptop hardware fixes (facter covers them).

- **now** (one at a time, each decided together first):
  1. keyring: app passwords and logins remembered, unlocked at login.
     **done** (2026-12-17): gnome-keyring (what Omarchy uses), unlocked by
     the console login's password through PAM; Seahorse ("Passwords and
     Keys") to see them; no SSH agent (the key has no passphrase). A
     fingerprint login leaves it locked: the first app asks once.
  2. USB drives, phones (MTP) and trash: udisks2 + gvfs, a pill on plug-in.
     **done** (2026-12-17): nothing mounts by itself. A drive icon on the
     bar appears while a removable drive is plugged in (accent while one is
     mounted); its popup (also Super+Ctrl+D, "Drives" in the launcher)
     lists drives: Mount (then opens it), Open, Unmount, Eject (unmount all
     + power off, "safe to remove" pill); "in use" explained when unmounting
     fails. gvfs gives apps the trash. Console login is password-only now
     (so the keyring unlocks; the finger still works everywhere else).
     **later, maybe**: "always mount this drive" for trusted drives; phones
     over MTP; network shares (SMB, sftp://, logins in the keyring);
     encrypted (LUKS) drives asking for their password; check NTFS/exFAT
     mount read-write. **learned**: `hyprctl binds` doesn't show the command
     of a Lua binding (check with `hyprctl binds -j`: modmask + key).
  3. a graphical file manager (Omarchy: Nautilus, Super+Shift+F).
     **done** (2026-12-17): Nautilus, Super+Shift+F, grid view by default;
     File Roller for archives, video thumbnails (ffmpegthumbnailer; PDF
     thumbnails come with the PDF viewer), right-click "Open Foot Here".
     Considered: Omarchy's own Files (folio: MIT, C++/Qt, not in nixpkgs,
     would need our own derivation + its colors.toml from our theme),
     Thunar, Nemo, Dolphin. Bookmarks: Nix writes the list once and
     Nautilus can change it, none yet.
     **done** (2026-12-18): the home folder's layout and the sidebar
     bookmarks: see "Home folder layout".
  4. default apps: what opens PDFs, images, video, links, folders.
     **done** (2026-12-17, `home/apps.nix`): folders Nautilus, PDFs/ebooks
     Zathura (theme colors from Stylix; Ctrl+R recolors pages), images
     Loupe, video + music mpv (with uosc controls and thumbfast previews),
     text/code Neovim in foot (our own nvim.desktop in ~/.local/share/
     applications replaces Neovim's terminal-only one), archives File
     Roller, web Zen. The table (mimeapps.list) is written by Nix:
     "Always use" in apps can't change it. Omarchy: omaview (its own) for
     images/media, Papers for PDFs. No PDF thumbnails in Nautilus (Zathura
     has no thumbnailer). **later**: email (mailto:) links.
     **learned**: the VM has no GPU and mpv refuses software rendering:
     shows its idle screen; `mpv --gpu-sw` plays (real hardware is fine).
- **next**:
  5. screenshots: full / window / region, saved to ~/Pictures, annotate
     (satty), a "saved" pill that opens it.
     **decided** (2026-12-17): Super+Ctrl+P = the selection tool (drag a
     region or click a window; Escape cancels); Super+Shift+P = a capture
     menu (moved to Super+Alt+P on 2026-12-18: Zen's private window) (Region / Window / Screen, "Include the pointer", room for
     recording from step 6). The screen freezes while selecting (wayfreeze).
     Copy to the clipboard only; the menu has an "Also save" switch that
     resets each time. Afterwards a thumbnail slides in at the bottom-right
     for a few seconds: click / Edit opens Satty (arrows, boxes, text,
     blur), Save, Close. Saves go to ~/Pictures/Screenshots **for now**
     (revisit with the home folder layout). No delay timer.
     **built** (2026-12-17): `home/bin/screenshot` (wayfreeze, slurp, grim,
     wl-copy) and `quickshell/capture/` (menu, thumbnail; Satty floats).
     **learned**: wl-copy stays running to serve the clipboard and keeps
     every open file of the script that started it (it held the script's
     lock: the next screenshot did nothing); close it for wl-copy (`9>&-`).
     The VM caches the shared repo (9p): an edited script may run old until
     `echo 3 > /proc/sys/vm/drop_caches`.
  6. screen recording: region / screen, with or without audio, a red dot on
     the bar to stop; maybe a webcam overlay.
     **decided** (2026-12-17): gpu-screen-recorder (GPU encoding; the VM
     has no GPU: wf-recorder there only). From the capture menu's "Record"
     (Region / Window / Screen) or Super+Ctrl+R (select a region or click a
     window, like Super+Ctrl+P; again = stop). Switches: desktop sound (on)
     and microphone (off), reset each time. While recording: a red dot and
     timer by the clock: pause / resume, stop. Afterwards the corner
     thumbnail: Open, Show in folder, Save as GIF, Delete. Files in
     ~/Videos/Recordings **for now** (home folder layout). Not now: instant
     replay, webcam overlay.
     **built** (2026-12-17): `home/bin/record` (start / toggle / stop /
     pause / gif), `home/bin/select-area` (shared with screenshot),
     `bar/RecordIndicator.qml`, the menu's Record section. GIF: two ffmpeg
     passes (palette), 15 fps, at most 960 wide: big files (30 MB for 50 s).
     The dot uses the theme's "red" (Dune's is dark amber).
     **learned**: Intel GPUs need intel-media-driver for VA-API (Mesa only
     covers AMD): without it gpu-screen-recorder finds no encoder. Now
     added when the hardware report has an Intel GPU (hardware.nix). Tested
     on the laptop: GPU recording, pause/resume.
  7. window and workspace keys: Super+Tab next/previous workspace, move a
     window/workspace to another monitor, swap windows, scratchpad, pop out
     (float + pin).
     **done** (2026-12-17, `bindings/tiling.lua`): Super+Tab / Shift+Tab
     next / previous workspace with windows (wraps), Super+Ctrl+Tab the one
     before, Super+wheel; scratchpad Super+S (show/hide), Super+Alt+S (send
     a window); Super+M maximize (bar stays); Super+O pop out (30% size,
     bottom-right, pinned; again = back; also `hyprctl eval 'my.pop_out()'`).
     Not wanted: swap, monitor moves, tabbed groups, Alt+Tab, more close
     keys. Direction keys stay hjkl when added later.
     **learned**: in the VM, Super bindings can't be pressed from outside
     (QEMU sendkey, wtype); test the actions with `hyprctl dispatch` /
     `hyprctl eval` instead.
  8. key bindings cheat sheet (Super+K), searchable.
     **decided** (2026-12-17): no animations that weren't asked for. Layers
     (panels, Walker, cheat sheet, popups, thumbnail) appear at once:
     Hyprland's layer animations are off in hypr/lookandfeel.lua, for every
     theme. Removed from Quickshell: the thumbnail slide, the tray's width
     slide, the switch knob. Kept (asked for): notification popups sliding
     in, the status pill from the clock. Kept for now: the blinking
     "in progress" indicators (connecting, recording paused, fingerprint).
     **done** (2026-12-17): every binding is made with `my.bind(keys,
     "Section: what it does", action)` (hypr/bindings/bind.lua), which sets
     Hyprland's description and remembers the action. The sheet is a
     Walker menu (home/bin/keybindings-menu; first built in Quickshell,
     moved to Walker the same day): it reads `hyprctl binds -j` each time,
     sorts by section, Walker searches, and Enter runs the entry
     (`hyprctl eval "my.run('SUPER + Q')"`). Numbered runs (Super+1…0)
     show as one row. Not listed (not chosen): keys inside apps (capture
     menu, Satty, foot, zsh).
  9. touchpad gestures (3-finger swipe between workspaces).
     **done** (2026-12-17): copied from my Omarchy setup (Mac-like):
     natural scroll, scroll 0.2, three-finger drag (drag_3fg), Magic
     Trackpad pointer 0.35 (input.lua); gestures (gestures.lua): 3 fingers
     left/right previous/next workspace (only without three-finger drag),
     4 fingers left/right take the window along, 4 down fullscreen.
     Omarchy's 3 up (AI console) / 3 down (Omarchy menu) not copied.
     **open**: the `syna8018` touchpad block in input.lua matches neither
     machine (the laptop's is `elan-touchpad`).
  10. lid + external monitor (already under Power "revisit"), a key to turn
      the laptop screen off or mirror it.
      **done** (2026-12-17), as a new **display popup** (screen icon right
      of the battery; quickshell/display/): brightness (moved from the
      power popup), night light, idle dim / screen off (lock / suspend stay
      in the power popup), and "When the lid closes": with a monitor
      (laptop screen off (default) / suspend / nothing) and without one, on
      battery and plugged in (suspend then hibernate (default) / suspend /
      hibernate / lock / screen off). Choices are dropdowns (ui/Choice.qml):
      times as pills, actions as tiles like the session buttons. All the
      old click-to-cycle settings became dropdowns.
      How: Hyprland's lid switch calls `qs ipc call display lid closed|open`
      (hypr/bindings/lid.lua); Quickshell holds logind's handle-lid-switch
      inhibitor while it runs (logind's suspend is the fallback). Laptop
      screen off = `hl.monitor({ disabled = true })`; back on =
      `hyprctl reload`. Unplugging the last monitor with the lid closed
      does the "without a monitor" action. Suspend-then-hibernate wakes and
      hibernates after 2 h (laptop.nix). Hibernate options hide until the
      machine can hibernate (laptop: needs one reboot for the resume
      device). Also: at 5% battery, after a 30 s warning: only warn /
      suspend / hibernate (default) / shut down (power popup).
      Tested on the laptop with a headless output as the monitor: lid
      close turns eDP-1 off and moves its workspaces, open turns it on.
      Still to try by hand: the real lid, both cases.
      **deferred**: monitor management (arrangement, mirror, display menu
      or key, remembering per monitor, unknown monitors, the old Fedora
      panel rule in hyprland.lua).
- **then**:
  11. colour picker (hyprpicker).
      **done** (2026-12-17): Super+Ctrl+C or "Colour picker" in the
      launcher (home/bin/colorpicker): screens freeze with a magnifier,
      click copies the hex code (lower case), the clock's pill shows it
      with a dot of the colour (`qs ipc call status color`). **learned**:
      hyprpicker 0.4.8's --quiet also hides the picked colour.
      **later, maybe**: a history of picked colours (last few, e.g. in the
      capture menu).
  12. text from the screen (OCR); QR codes (scan from screen, Wi-Fi password
      as a QR for a phone).
      **done** (2026-12-17): one tool, home/bin/screen-text (Super+Ctrl+T,
      the capture menu's Text (T), or "Text from screen" in the launcher):
      freeze, drag an area or click a window; a QR code in it is copied
      (a link: the pill offers Open; a Wi-Fi code: the password is copied
      and the pill offers Join), otherwise Tesseract (English only) reads
      the text, which is copied. The pill can carry a button now
      (`qs ipc call status offer icon text label command`; 8 s, stays while
      hovered). Sharing: the connected network's row in the Wi-Fi popup has
      Share: the networks box shows its QR code (home/bin/wifi-qr, from
      NetworkManager's saved password) and the password, hidden until
      clicked. **learned**: a QR code on screen must not be scaled (uneven
      squares) and needs the standard 4-square white border, or readers
      fail; the picture is shown at its own size.
  13. theme and wallpaper switching from a menu (with Stylix and the theme's
      animation style, see Notifications "later").
      **built** (2026-12-17, branch `stylix`): the themes as files, Stylix,
      wallpapers, the animation style as a theme setting; see Theming. The
      menu itself is open.
  14. calendar (and weather) from the clock.
  15. reminders and timers.
  16. updates indicator (flake inputs older than a week) + "Update" in the
      menu (flake update + rebuild).
  17. "command not found: it's in nixpkgs as X": nix-index + comma.
  18. toggles menu: bar, gaps, transparency, animations, idle lock, touchpad.
  19. keyboard layouts / input methods (if needed).
  20. share menu (file or clipboard to phone via LocalSend / Tailscale).
- **small touches**: screensaver in Quickshell (clock / photos / animation
  at idle, before the lock); keep awake on a key and "for 1 h"; battery time
  on a key and "charged to limit" pill; calculator on a key; minimize
  (Super+M); hot corners or a workspace overview; quiet during calendar
  meetings (after 14).

### Previous dotfiles (github.com/RubenMovsesyan/dotfiles)

chezmoi-based, for macOS/Arch/Ubuntu/Fedora. What carries over, and what Nix
replaces:

- **reuse as plain files** (linked live, so edits need no rebuild):
  - Hyprland config in Lua (needs Hyprland >= 0.55; stable has 0.57.2), split
    into modules: envs, autostart, lookandfeel, workspaces, input, windows,
    bindings (tiling, clipboard, media, quicklaunch). Monitor rules match by
    monitor description, so they already work on any machine.
  - neovim (LazyVim), tmux, yazi, btop, starship. (alacritty and ghostty are
    replaced by foot.)
- **reuse, but revisit against Quickshell**: waybar (bar), mako
  (notifications), swayosd (volume/brightness popups; replaced by the
  Quickshell OSD), walker + elephant
  (launcher and menus), awww/swww + random-bg (wallpaper), the walker menus
  (power, theme, terminal switcher, emoji, symbols).
- **TUI helpers in quick-launch bindings**: btop, wiremix (audio), bluetui
  (Bluetooth), impala (Wi-Fi), hyprshot (screenshots), nightlight.
- **zsh**: config split into envs / aliases / functions (compression, drives,
  transcoding) / shell / inputrc. Keep the files; drop the per-OS branches.
  Plugins (syntax highlighting, zsh-bat) come from Home Manager instead of
  oh-my-zsh. zoxide replaces `cd` (`--cmd cd`), `y` = yazi with cd-on-exit.
- **replaced by Nix**: the package install script and bootstrap, oh-my-zsh,
  nvm and pyenv (project environments do that now), the OS detection.
- **open**: `package-menu` (an Arch package picker: drop, or redo for Nix?),
  `webapp-create`/`webapp-remove`.
- **dropped**: the hourly `dotfiles-sync` auto-commit timer.
- Not needed on NixOS: i3 and aerospace configs, doom emacs (unless I want it).

### Display settings popup (built 2026-12-18)
- **decided**: a "Displays" popup, a centred card (not under the bar),
  opened from the display popup's "Display settings…" button, Walker's
  "Displays" entry and `qs ipc call display settings`. No key binding.
- **decided**: per monitor: on/off (never the last one on), resolution and
  refresh rate (the modes it reports), scale (only scales Hyprland accepts
  for that mode: it silently snaps others), orientation (0/90/180/270),
  mirror another screen, variable refresh rate (off / on / fullscreen
  only), 10-bit colour.
- **decided**: several monitors are arranged by dragging them on a map;
  they snap edge to edge.
- **decided**: Apply takes effect at once, then "Keep these settings?
  Reverting in 15 s": without Keep it goes back by itself (a black or
  unreadable screen fixes itself).
- **decided**: kept settings are saved where Nix never writes:
  `~/.local/state/hypr/monitors.lua`, read by hyprland.lua after the "best
  mode, auto scale" fallback; it replaces `~/.config/hypr/monitors.lua`.
  Monitors are matched by description (`desc:BOE 0x07C9`), so settings
  follow a monitor to another port. The old `~/.config/hypr/monitors.lua`
  is still read while the popup's file doesn't exist.
- **built**: after a size change only monitors that now overlap or come
  loose move (to the nearest spot beside the others, lined up); a monitor
  turned back on or unmirrored starts at the right.
- **built**: the "Keep awake" switch lives in the display popup only (it
  was in the power popup too; removed 2026-12-31).

### Compose key (built 2026-12-21)
Like Omarchy's: Caps Lock starts a compose sequence.
- **decided**: Caps Lock is Compose (`compose:caps`; Omarchy's older
  setup, not its newer Shift+Caps). No Caps Lock.
- **decided**: sequences: Compose space n = full name, Compose space e =
  this machine's git email (both from settings.nix, never in the repo), and
  the standard list (accents: ' e = é etc.). Not Omarchy's emoji set.
- **built**: `home/compose.nix` (~/.XCompose, Linux only) and
  `home/config/hypr/input.lua`. No input method (Omarchy runs fcitx5):
  apps read ~/.XCompose themselves. GTK apps did nothing with Compose
  until `GTK_IM_MODULE=simple` (modules/desktop/default.nix): by default
  GTK hands keys to the Wayland input-method protocol, and nothing serves
  it. VM-tested (accents, name, email): foot, Nautilus and Zen, opened
  from Walker too.
- **later**: the Mac. No compose key there. Candidates: Raycast (Caps Lock
  as Hyper Key + script commands for name/email, snippets with keywords),
  a DefaultKeyBinding.dict (prefix-key sequences, native apps only),
  Espanso.

### Theming
- **decided** (2026-12-17): Stylix, for the least upkeep (I don't switch
  themes often): it themes every app it knows from one theme; generated
  looks are fine (no hand-made per-app files). Built on the `stylix` branch
  to throw away easily.
- **built** (2026-12-17, branch `stylix`):
  - `themes/defaults.nix`: everything a theme can set, at today's values:
    polarity, fonts (mono CaskaydiaCove, sans/serif DejaVu, sizes), cursor
    (Adwaita 24), icons (Adwaita), opacity (all solid), and `look` for what
    Stylix lacks: Hyprland gaps/rounding/border gradient/animation style
    ("snappy" or "none"), the bar (height, font size, opacity) and the
    slide (easing + durations of the clock pill and notification popups).
  - `themes/<name>/default.nix`: the 16 base16 colours + the wallpaper, and
    anything that theme changes (Space Gray: its slate border). All four
    converted; colours by role, not hue (base0D = the accent, base08 the
    old "red", base0F the old blue); prompt, Walker and borders match the
    old ones.
  - `modules/desktop/theme.nix`: `my.theme` (a folder in themes/, default
    dune) -> Stylix (NixOS module; it adds itself to Home Manager).
    Stylix themes GTK, Qt, foot (now `programs.foot`), btop, yazi, starship
    (its palette; our prompt uses slot names), Zathura, mpv, tmux (via
    `tmux/theme.conf`, our tmux.conf is live), the cursor, fonts, the
    console and the Limine menu (wallpaper behind it).
  - `home/theming/`: Quickshell (`theme.json`: colours by our names, font,
    bar, slide), Hyprland's look (`hypr/current_theme.lua`) and the lock
    screen, Walker (one theme, `config/walker/theme/`, colours as
    `@base0X`), the wallpaper (swaybg service). `my.palette` = the colours
    by slot and by our names.
  - Neovim keeps its own colour scheme (Stylix's neovim target off).
  - **learned**: a switch replaces files' links instead of changing them,
    and programs that read their theme once keep the old one: Quickshell
    (fixed: Home Manager calls `qs ipc call theme reload` when theme.json
    changes), Walker (fixed: a user service restarted on change). Open
    terminals and GTK apps keep the old colours until reopened.
  - **learned**: hyprpaper 0.8 (Stylix's wallpaper target) draws with the
    GPU and crashes without one (the VM): swaybg instead. Try a theme in a
    VM without editing the repo:
    `nix build --impure --expr '((builtins.getFlake (toString ./.)).nixosConfigurations.vm.extendModules { modules = [ { my.theme = "yosemite"; } ]; }).config.system.build.vm'`
  - Not themed yet: Satty (no Stylix target), Zen (Stylix needs its
    profiles managed by Home Manager), icons stay Adwaita.
- Each machine's theme is a bootstrap.sh question (written to
  `/etc/nixos/settings.nix` as `my.theme`); rmlaptop: delicate_unity.
- **open**: switching from a menu. Switching is a rebuild (`my.theme`). A
  menu would build every theme as a NixOS specialisation (switch in
  seconds, but every rebuild builds all of them and each shows in the boot
  menu). Decide after living with it.
- **open**: the bar is see-through (`look.bar.opacity = 0`), hard to read
  on a bright wallpaper (Dune's): a solid/half bar, or darker wallpapers.

### Audio
- **decided**: PipeWire with Bluetooth audio.
- **audio widget (built 2026-12-16: all 10, to trim after testing on
  hardware)**: `home/config/quickshell/audio/` (`Audio.qml` holds the state
  and actions, `AudioPanel.qml` the popup) and `osd/Osd.qml`.
  1. Hover card: output + volume, mic + muted, now playing, apps playing.
  2. Bar icon: scroll ±5%, right click mutes, click opens the popup; warm
     color when muted.
  3. Output: volume, mute, choose the default output (type icons).
  4. Microphone: volume, mute, live level drawn under the slider, choose the
     input.
  5. Bluetooth headphones: "High quality / Headset (mic)" switch (A2DP vs
     HFP, read with pw-dump, set with wpctl). Together with 3 this is "use as
     sound output" from the Bluetooth plan.
  6. Now playing (MPRIS): art, title, artist, previous / play-pause / next;
     click the app name to switch between players.
  7. Apps playing sound: last, in a fixed-height box; volume + mute each.
  8. Move an app to another output (its chevron; `pw-metadata
     target.object`, WirePlumber remembers it per app).
  9. Volume above 100% (to 150%), a switch, off by default; saved in
     `~/.local/state/quickshell/audio.json`. Turning it off brings anything
     above 100% back down.
  10. OSD in Quickshell replaces swayosd (package, config, theme files
      removed): media keys call `qs ipc call audio up|down|mute|micMute`
      and `qs ipc call brightness up|down` (brightnessctl), so the limit in
      9 holds and the OSD shows; it also shows when something else changes
      the volume, except while the popup is open. Only on the focused
      screen, clicks pass through.
  - Tested in the VM (virtual sound card + a second output "Test Speakers",
    mpv playing tones as apps/players): all of the above except 4's level
    (the VM mic is silent), 5 and brightness (no Bluetooth audio or
    backlight there). Those are for the laptop.
- **plugboard and EQ (decided 2026-12-16: our own app, built later)**:
  fine control over routing (which inputs/apps go to which outputs, like a
  patchbay, set up easily whatever is plugged in) and an equalizer. We make
  our own instead of using qpwgraph / Helvum / EasyEffects: see "Our own
  apps" below. What it can build on, in PipeWire itself: links (`pw-link`,
  or libpipewire directly), virtual devices, filter-chain for a parametric
  EQ (it can load AutoEQ headphone profiles), WirePlumber rules for where
  things go by default.
- **later**: music production (low-latency audio). Configure when needed.

### Everyday apps
- **decided**: allow unfree packages (`nixpkgs.config.allowUnfree`): needed for
  NVIDIA, CUDA, Discord and Spotify.
- **decided**: Zen browser, always the latest release. It isn't in nixpkgs, so
  it comes from a community flake (`modules/flake-packages.nix`); pick the
  flake at build time (e.g. `0xc000022070/zen-browser-flake`).
- **decided**: Discord (official client) and Spotify.
  - **later**: alternatives to the official client: Vesktop (better Wayland
    screen sharing, with audio), or a native Discord client if one is out by
    then (check at build time).
- **later**: default configs for apps, starting with Zen (settings,
  extensions, ...), so a new machine starts with them already set up.
- **wanted** (2026-12-18): Zen's keyboard shortcuts set from the config,
  not by hand after installing. Possible: the Zen flake we use
  (`0xc000022070/zen-browser-flake`) has a Home Manager module, and
  `programs.zen-browser.profiles.<name>.keyboardShortcuts` writes the
  profile's `customKeys.json` (what about:keyboard edits). Only the listed
  shortcuts are set; ones changed in Zen itself stay. See the flake's
  `examples/11-keyboard-shortcuts.nix`. Catch: Zen reads the file at start
  and locks it while running, so close Zen before a rebuild that changes
  them.
  **decided** (2026-12-18): Zen through its HM module (home/zen.nix: it
  installs Zen and manages the profile, "default" in ~/.config/zen/default),
  with Super shortcuts REPLACING Zen's Ctrl ones: Super+T new tab, Super+L
  address bar, Super+W close tab, Super+Shift+T reopen closed tab,
  Super+Shift+P private window. Hyprland gives those keys up: btop moves to
  Super+Alt+T (Super+Ctrl+T is screen text), the capture menu to
  Super+Alt+P. A machine that ran Zen before: move its profile folder to
  ~/.config/zen/default once, with Zen closed.
- **later**: password manager, none for now. Considered: Bitwarden
  (recommended: open source, everywhere, SSH keys), 1Password, KeePassXC.
- **later**: everything else.

## Optional groups

### Virtualisation (`my.virtualisation`, off by default)
- **decided**: in the config, each switchable on per machine:
  - QEMU + virt-manager (libvirt): also a way to test this config on the
    desktop later.
  - Podman (not Docker), with the `docker` command name for compatibility.
  - Waydroid (Android apps).

### Gaming (`my.gaming`, off by default; on for the desktop)
- **decided**: all launchers: Steam (with Proton-GE added), Heroic (Epic, GOG,
  Amazon), Lutris (everything else), Prism Launcher (Minecraft; added
  2026-12-18, `my.gaming.prismlauncher`). 32-bit graphics libraries for Steam.
- **decided**: performance tools: MangoHud (FPS/temperature overlay), gamemode
  (temporary performance boost while a game runs), gamescope (gaming
  compositor: scaling, frame pacing).
- Controllers are covered by Peripherals.
- **later**: emulators.

### Creative (`my.creative`, off by default)
- **decided**: in the config but every app switched off, ready to turn on:
  Blender (with CUDA on NVIDIA machines), GIMP, Krita, Kdenlive,
  DaVinci Resolve, Audacity, OBS.
- **later**: music production (DAWs, low-latency audio) goes in this group.

## Data

- **later**: automatic backups (suggested: restic, encrypted and deduplicated;
  destination to decide: external drive, NAS or cloud).
- **later**: file sync between machines (Syncthing).
- **decided**: ext4, not btrfs. NixOS generations already cover the system and
  dotfiles; btrfs snapshots would only add an "undo" for personal files on
  the same disk, which backups will cover. Limine doesn't need btrfs (it
  boots from the FAT EFI partition). Note: switching to btrfs later means
  reformatting, so it's a decision for install time.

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
- **decided**: project templates in this repo (`templates/`), for C++, Python
  and Rust: `nix flake init -t $NIXCONFIG#cpp` writes a `flake.nix`
  (devShell) and `.envrc` into a new project.
  - C++: C++23 with clang, clangd, debugger; match my existing C++ project
    setup (buildcpp). Python and Rust: contents to settle at build time.
- **decided**: templates are only a starting point. Any project can have its
  own hand-written `flake.nix` with whatever it needs, or its `.envrc` can
  point at any other flake's devShell (`use flake <path-or-url>#<name>`), e.g.
  one shared by several projects.
- **open**: project services (databases etc.) without Docker, e.g. devenv.
- **open**: secrets for projects (a git-ignored `.env` loaded by direnv?).

## Machine-local settings (built 2026-12-18)
What only one machine needs (its extra drives, a NAS, a service, a
package, a hardware quirk, turning a shared default off) without putting
it in the public repo or in bootstrap's settings.nix.
- **decided**: `/etc/nixos/local/*.nix` (NixOS modules) and
  `/etc/nixos/local/home/*.nix` (Home Manager, main user): every .nix file
  there is read at each build (flake.nix, mkHost), sorted, hidden ones
  skipped. A subfolder rather than all of /etc/nixos: tools write the rest
  (bootstrap rewrites settings.nix, the installer leaves its own
  configuration.nix there, which must not be read).
- **decided**: the folder belongs to the main user (systemd-tmpfiles, at
  boot and every switch): edit and commit without sudo; applying still
  needs sudo. No more power than the user's own repo checkout already has.
- **decided**: it's a git repo of its own, never pushed; `rebuild` (and
  `deploy.sh` on the target) commits whatever changed first, so every
  build has its snapshot (`home/bin/nixos-local commit|log|path`).
- **decided**: `~/.nixos-local` links to it (hidden, home/folders.nix).
- **decided**: secrets never in there (each build copies /etc/nixos into
  the world-readable Nix store): `/var/lib/secrets/` (root only, made by
  tmpfiles), settings point at files there.
- **built**: modules/system/machine-local.nix, flake.nix, home/bin/
  nixos-local, rebuild, deploy.sh (also fetches local/, without .git), the
  machine-local skill, the this-machine skill lists the files. Tested: a
  fake machine folder (drive, mkForce override, my.* override, Home
  Manager file; hidden and non-.nix files skipped), and in the VM (owner,
  link, first commit makes the repo).
- **next on the desktop** (after installing): `local/drives.nix` with the
  two external SSDs (by UUID, nofail, 10 s timeouts, as in the old fstab).

## Any user, not just mine (decided 2026-12-18)
- **decided**: this is an OS config, not one person's: the main user's name
  is a machine setting, `my.user.name` in /etc/nixos/settings.nix. bootstrap
  writes the account it runs as (the one made in the installer, or an
  existing system's user); it refuses to run as root. One main user per
  machine gets the desktop, dotfiles and skills.
- **decided**: `my.user.fullName` (a bootstrap question, default the
  account's own name): the account's description and git's user.name
  (was hardcoded). Passwords stay out of the config: the existing account
  keeps its password and uid.
- **decided**: no SSH keys in the repo (mine allowed logins on every
  machine). SSH takes the user's password (no root login), so a new machine
  can be reached at once without touching sshd; keys, when wanted, go in
  that machine's ~/.ssh/authorized_keys (no rebuild, no option).
- **decided**: the VM's user is `user` / `test`, so nothing depends on my
  name. The repo bootstrap clones stays mine by default (NIXCONFIG_URL
  changes it).

## Agent skills (decided 2026-12-17)
- **decided**: the system comes with skills (the Agent Skills format,
  `SKILL.md` + topic files) so agents (Claude Code, Codex) can work with
  the OS. All seven: nixos-system (how this machine is built, applying and
  rolling back changes, privacy rules), software (try/find/add packages, no
  global toolchains), desktop (Hyprland via hyprctl, windows, monitors,
  capture scripts, clipboard), shell-ipc (`qs ipc`: pills, offers,
  notifications, display, theme), theming (themes/ format, new themes,
  switching), diagnose (logs, services, failed rebuilds, hardware, network,
  audio, Bluetooth, power), projects (templates, devShells, direnv).
- **decided**: agents may do anything, except that sudo (and so activating
  a system, /etc/nixos, deleting generations) needs my OK.
- **decided**: system skills in `agents/skills/` (repo), linked live into
  `~/.agents/skills/` (Codex, Omarchy's convention) and `~/.claude/skills/`
  (Claude Code), one folder per skill so skills installed from elsewhere sit
  next to them. Repo-only skills (nixconfig-dev, vm-testing) in
  `.agents/skills/`.
- **decided**: generated reference files next to the hand-written ones
  (the `my.*` options from the module system, the current theme, Quickshell
  IPC targets), and a `nix flake check` test of every skill's frontmatter.
- **decided**: the repo lives at `~/.local/share/nixconfig` on every
  machine (`$NIXCONFIG`, `my.dotfiles.repo`): with the system's own data,
  out of the way of my projects, editable without sudo. bootstrap.sh
  clones it over HTTPS (no login) and sets the push URL to SSH, making a
  key if there is none and showing it to add on GitHub.
- **built** (2026-12-18): the seven skills, linked file by file (so
  generated files and skills from elsewhere sit in the same folders);
  generated `nixos-system/options.md` (every my.* option, its default,
  description, file and the value on this machine), `theming/current.md`,
  `shell-ipc/ipc.md` (from the QML's IpcHandlers); `nix flake check`
  checks names, descriptions and links; `.agents/skills` has
  nixconfig-dev and vm-testing (`vmctl.py`: start, login, sh, shot, keys,
  stop the VM), `.claude/skills` links to it.
- **learned**: HM loads `home/` as a path (not `import`), or option
  declarations lose their file names. A new skill file needs a rebuild
  for its link; edits to existing ones are live.

## Personal skills, skill repos and plugins (decided 2026-12-25)

Replaces ~/Agent/personal-skills (its own repo, link script and 10-minute
auto-sync), which is retired. The system's own skills (above) stay as they
are.

- **decided: permanent skills live in this repo** (public), on every
  machine, linked live like the system's skills: agents/personal/skills/,
  and agents/personal/plugins/ for plugins. Only skills I really use:
  personal-skills is reviewed one skill at a time, each one moved here or
  retired.
- **decided: other skill repos are listed per machine**, never shared:
  `my.skills.repos` in ~/.nixos-local/home/skills.nix. What every machine
  should have is a permanent skill instead.
- **decided: a script clones them** (~/.local/share/agents/repos), not Nix
  (no flake inputs, no store copies): skills stay editable in place,
  private repos use my own git login, an update needs no rebuild. Nix only
  holds the list. Skills are found in `skills/` (categories included) and
  `plugins/*/skills/`, with include/exclude and a path per repo.
- **decided: updates are manual**, by the script, showing what changed
  (skills are instructions agents follow). A repo with a `flake.nix` is
  kept up to date through its flake instead. No repo has one yet: how is
  open until the first does.
- **decided: plugins work the same way.** Links carry only a plugin's
  skills, so its clone is registered with each agent as a local plugin
  (hooks, agents, MCP servers). A repo is used as skills or as plugins,
  never both (no duplicates).
- **decided: a sandbox for drafts, outside any git repo**:
  ~/.local/share/agents/sandbox, with a link in my home,
  ~/SkillSandbox. Drafts are linked for the agents at once, to test them; a
  finished one moves to the permanent skills or into one of the cloned
  repos. A skill teaches agents this workflow.
- **decided: links** go in ~/.agents/skills (Codex, Devin), plus
  ~/.claude/skills for Claude Code. The script removes only links it made.
- **built** (2026-12-25): agents/personal/skills/, linked by
  home/agents.nix. Reviewed so far: cpp-project (permanent; now with a
  flake.nix + .envrc in its template, SSH-only submodules; the `projects`
  skill points to it for new C++ projects); ios-cpp-app (permanent, Macs
  only: `macOnly` in home/agents.nix; a flake.nix without a compiler,
  `mkShellNoCC`, since iOS needs Xcode's; its starter app moved to the
  scene life cycle, which the iOS 27 SDK requires).
- **decided and built: vibe-review is a review in Hunk**, rewritten: only
  when asked, the agent loads a trimmed diff into the Hunk window I have
  open in that directory (it never opens one). Left out: tests, docs, lock
  and generated files, comment blocks (single-line ones stay), imports,
  formatting, and the wiring the agent recognises; interfaces in headers
  stay; what was hidden is said in chat. Short agent comments only on
  non-obvious logic, and its questions, are in Hunk; I answer there, and
  the agent picks the answers up when I'm back in the chat. Hunk filters by
  file only, so scripts/review.py writes a patch (real line numbers) and
  loads that. explain-code is retired: what was useful is in here.
  Settled threads are removed from Hunk without asking, my notes included:
  once a note is understood there is no reason to keep it.
- **decided and built: research-branch** (permanent), cut down to three
  jobs on any branch, without the old scratch/<user>/ naming: convert
  research into a feature (a clean branch built from what was learned),
  extract chosen commits, split a history by topic (backup branch first).
- **retired so far**, besides those above: link-skills, sync-skills (the
  script replaces them), iterate, skill-builder, skill-sanitizer,
  temp-env, tidy.
- **built: wiring-only and up-to-date** (permanent): project commands run in
  the project's own environment; wiring-only knows buildcpp and shaders;
  up-to-date finds the base branch itself. The review of personal-skills is
  done: 6 permanent, 11 retired.
- **decided and built: format-cpp** (permanent): my C++ layout, as a
  .clang-format and a script (tools/format) that adds what clang-format
  can't: blank lines after blocks and between functions, grouped includes.
  The skill has the only original; cpp-project and ios-cpp-app copy it into
  new projects. ios-cpp-app now follows cpp-project's conventions for the
  project layout and lists only what is different for iOS.
- **decided: self-evolving skills are dropped**: skillvolution,
  skillvolution-engine and evolve-skill are retired; skills that had their
  footer and usage log (skillvolution_state/) move here without them.
- **decided: rebuild once, at the end** of the review (after deleting the
  old links into ~/Agent/personal-skills, which are in the new links' way).
- **decided: the bundle id prefix of my iOS apps is a machine setting**
  (`my.apple.bundlePrefix`, optional), asked by bootstrap.sh on Macs next
  to the git name and email; the skill reads it from this-machine.
- **built: the `skills` command** (home/skills.py, home/skills.nix: list,
  sync, update, new, promote) and the `skill-dev` skill. In Python, from
  Nix: macOS's bash is too old. Repo URLs must be SSH. Plugins: Claude Code
  loads a plugin folder linked into ~/.claude/skills in place, Devin links
  it (`devin plugins install --local`), Codex installs a copy (from a
  marketplace the script generates), so sync reinstalls it when its files
  change. ~/.claude/skills is therefore a folder of its own, not a link to
  ~/.agents/skills. Not tested: Devin (work machine).
- **decided and built: rtk on every machine** (home/agents.nix, from
  nixos-unstable). Its hook goes in the agents' own settings: `rtk init -g`
  once per machine.
- **decided: caveman** (it was installed twice: as a plugin, and as copied
  skills) is the first repo in my.skills.repos, as a plugin, on the Mac.
- **switched over: the Mac** (2026-12-25): old links, the auto-sync job and
  ~/Agent are gone. On another machine that had personal-skills: pull and
  rebuild, then remove its old links, sync job and clone the same way.
- **later**: the `team` plugin stays in ~/AgentDev for now. Permanent
  plugins (agents/personal/plugins/): when there is one.

## Home folder layout (decided 2026-12-18)
- **decided**: the standard folders are Documents, Downloads, Pictures,
  Videos, Projects, Scratch and Games, created and registered by the
  config (xdg.userDirs), so apps and the file manager use them. No Music,
  Desktop, Templates or Public.
- **decided**: Scratch is for things to keep across boots for a while,
  which may be wiped. /tmp is for things that don't need to survive a boot.
- **decided**: Games holds Heroic's (and Lutris') installs.
- **decided**: screenshots stay in ~/Pictures/Screenshots, recordings in
  ~/Videos/Recordings (no longer "for now").
- **decided**: no impermanence (wiping home at boot): /tmp does that job.
- **decided**: ~/Projects is where projects usually go, but it's not a
  rule: nothing enforces it.
- **decided**: Scratch never cleans itself; the skills (this-machine,
  nixos-system) tell agents what it's for.
- **decided**: hidden files at the top of home stay where programs put
  them (they're hidden for a reason).
- **decided**: agent skills are linked as whole folders; generated facts
  are a separate `this-machine` skill made by Nix.
- **built** (2026-12-18): home/folders.nix; /tmp emptied at boot
  (`boot.tmp.cleanOnBoot`; NixOS didn't before).
- **todo**: delete the laptop's leftovers (~/.config/mimeapps.list.hm-backup,
  ~/.local/share/my-theme, ~/Projects/test_project*).

## Our own apps (later, decided 2026-12-16)

A part of this repo for apps we write ourselves, for my specific needs in
this system (not general-purpose software).
- **where**: its own folder (e.g. `apps/<name>/`), each app packaged by the
  flake and installed like any other package.
- **UI**: still to decide. Maybe Quickshell for the UI only (popups that fit
  the bar), with the app's own logic in a real program behind it; maybe a
  normal window app.
- **first app: audio plugboard + EQ** (see Audio): route inputs, apps and
  outputs like a patchbay, with saved setups that apply whatever is plugged
  in; a parametric EQ per device. Built on PipeWire directly.
- **open**: language(s), how an app talks to its Quickshell UI (IPC, D-Bus,
  a socket), how apps are tested in the VM.

## Testing on real hardware (decided 2026-12-16)

- The laptop is tested from the desktop: `./deploy.sh rmovs@<laptop>`
  builds here, copies the result over SSH, updates the
  laptop's repo copy (live dotfiles) and switches. No pulling or building
  on the laptop. Its machine files stay on it (`/etc/nixos`); deploy.sh
  fetches them for the build.
- Claude may SSH into the laptop to test and inspect.

## macOS (built and switched on the Mac 2026-12-20)

The Mac (Apple Silicon, `aarch64-darwin`; now on the old chezmoi dotfiles)
joins this flake. Nix manages **only my user's dotfiles and project
environments**; macOS and global software stay as they are.

- **decided: Home Manager on its own, no nix-darwin.** A
  `homeConfigurations.mac` next to `nixosConfigurations`; switching is
  `home-manager switch` (no sudo, touches only my home folder). nix-darwin
  (Dock/Finder defaults, declared Homebrew) can come later; nothing here
  blocks it.
- **decided: Homebrew installs global software**, imperatively
  (`brew install` whenever, no list in the repo): GUI apps (casks: Ghostty,
  AeroSpace, Raycast, Karabiner, browsers), Claude Code / Codex, one-off
  CLIs.
- **decided: the line between them.** A tool whose config this repo owns
  comes from Nix too, through the same `home/*.nix` as Linux (zsh +
  plugins, starship, tmux, Neovim, fzf, zoxide, bat, eza, yazi, btop,
  lazygit, gh, direnv), so config and program versions match on every
  machine. A GUI app from Homebrew can still have its config here (linked,
  app not installed by Nix). Compilers/interpreters: project flakes only
  (templates/ + direnv), as on Linux; Apple's Command Line Tools stay.
- **decided: as close to Linux as possible.** Same home modules and live
  config files; Mac differences are small and explicit (`isDarwin` in
  Nix, `[[ $OSTYPE == darwin* ]]` in shell files), not a second copy.
- **decided: terminals.** foot on Linux, Ghostty on the Mac. Both configs
  in the repo; each machine links only its own (no foot config on the
  Mac, no Ghostty config on Linux).
- **decided: theme.** Stylix's Home Manager module on the Mac, same
  `my.theme` and themes/ as Linux (Ghostty, bat, btop, yazi, tmux,
  starship colours).
- **decided: no global Python.** pyenv, pyenv-virtualenv and the
  `python`/`pip` aliases go; Python comes from project flakes.
- **built: repo layout.**
  - `home/default.nix` keeps the shared modules (shell, git, dev, scripts,
    agents); the Linux desktop ones (theming/, desktop, apps, folders,
    zen) are in `home/linux.nix`, imported only on NixOS (`imports` can't
    depend on pkgs, so not an `isLinux` test). `home/darwin.nix`: the
    Mac's own (Stylix, Ghostty, AeroSpace config, Homebrew on PATH, SSH
    key from the keychain).
  - The Mac links only `rebuild` and `nixos-local` from home/bin, and only
    the `projects` skill (+ a Mac version of `this-machine`); the others
    are about NixOS and the Linux desktop. Stylix's gtk, blender, forge,
    gdu and vencord targets are off on the Mac (they write files even
    without the app); no cursor theme there.
  - The `my.*` values home modules read from NixOS through `osConfig`
    (user name/full name, git email, theme) become Home Manager options:
    NixOS passes its values in; on the Mac the machine's settings file
    sets them.
  - The theme loading (themes/defaults.nix + the theme) is shared by
    modules/desktop/theme.nix and the Mac's Stylix setup.
  - Linux-only packages (parted, ...) behind `lib.optionals isLinux`.
  - The Mac's own files (settings.nix: user, email, theme; local/home/*.nix)
    stay on the Mac in `~/.config/nixconfig-machine` (no sudo);
    `rebuild`, `nixos-local` and `bootstrap.sh` detect macOS; the
    bootstrap app exists for aarch64-darwin too.
  - Project templates build for `x86_64-linux` and `aarch64-darwin`
    (tested on the Mac: python, rust, cpp; gdb Linux-only).
- **decided: the Mac's zsh extras** (old `zsh/mac`, `.zshrc`):
  - kept (home/darwin.nix): Homebrew on PATH, after Nix's tools; the SSH
    key's passphrase from Apple's keychain (macOS's own ssh-agent instead
    of starting one per shell).
  - dropped: oh-my-zsh (Home Manager has autosuggestions + syntax
    highlighting, like Linux); pyenv; nvm; Homebrew's CPPFLAGS / LDFLAGS /
    PKG_CONFIG_PATH / FFMPEG_DIR; MacPorts, MoltenVK/Vulkan, Swiftly,
    ghcup, `~/Programs`, `~/scripts`, shadercross, `~/.docker/bin`,
    `zed -n`; `~/.config/zsh/secrets` (doesn't exist).
  - `~/.zshrc.user` (sourced by the old .zshrc): its lines move to a
    `local/home/*.nix` file if still wanted.
- **converting**: install Nix (Determinate Systems installer: flakes on,
  survives macOS updates), clone to `~/.local/share/nixconfig`, build
  without switching (`home-manager build`), then switch with
  `backupFileExtension` so chezmoi's files are moved aside. Then:
  `chezmoi purge` (its state only), `brew uninstall` the tools Nix now
  provides (tmux nvim starship eza bat fzf zoxide jq yazi btop pyenv
  pyenv-virtualenv), remove `~/.oh-my-zsh`. Keep the chezmoi repo until
  the Arch machine is moved too.
- **switched** (2026-12-20): bootstrap.sh on the Mac. Chezmoi's files were
  moved aside as `*.hm-backup`; two of them were symlinks into chezmoi's
  themes (starship.toml, yazi/theme.toml), which Home Manager won't move:
  renamed by hand. Ghostty's old `config.ghostty` + `themes/current` too
  (Ghostty reads `config.ghostty` as well as Home Manager's `config`).
  Shells started before the switch keep the old PATH (pyenv shims...):
  restart terminals and Claude Code. Homebrew duplicates and pyenv
  uninstalled.
- **built** (2026-12-20): bootstrap.sh on a Mac does the rest of the
  first switch itself: moves aside links into a chezmoi checkout,
  `~/.tmux.conf` and Ghostty's `config.ghostty` / `themes/current`
  (as `*.hm-backup`) before activating, then offers to `brew uninstall`
  Homebrew's copies of what Nix provides or replaces (list in
  bootstrap.sh, kept in step with the home modules). For the second Mac.
- **todo**: build and check the Linux side of this change on the desktop
  (only evaluated on the Mac); Java (Homebrew openjdk) was dropped from
  PATH with the old zsh/mac: add back if needed; delete `~/.pyenv`,
  `~/.oh-my-zsh`, the `*.hm-backup` files and `chezmoi purge` once sure;
  keep the chezmoi repo until the Arch machine moves.
- **limits**: no VM for macOS; test with a second macOS user account first
  (a fresh "install"), roll back with `home-manager generations`.

## Other Linux distros and the carry-in shell (decided 2026-12-21)

Work: four shared Ubuntu servers (other users, GNOME desktops I don't
touch; I'm an admin; Ubuntu's version and apt are set by work, apt is
old). I use them over SSH.

- **decided: Home Manager on its own**, as on the Mac:
  `homeConfigurations.linux` (any distro, x86_64). Nix itself is
  installed system-wide (multi-user, the official installer; one sudo
  step). apt stays as it is for everyone; only my home changes.
- **decided: one bootstrap for all three kinds** (NixOS: `/etc/NIXOS`;
  macOS; any other Linux): it detects which and asks everything it needs
  first, then works without questions.
- **decided: terminal or desktop, per machine** (`my.desktop.enable`, a
  bootstrap question; on NixOS always on). Terminal: shell, git, Neovim,
  tmux, btop, direnv, templates; nothing GNOME sees (Stylix's GUI targets
  off). **later**: the desktop on another distro (Hyprland from Home
  Manager, nixGL, the session file, PAM for the lock screen: needs
  system files; maybe system-manager). The question is asked; choosing it
  says it isn't built yet and sets up the terminal.
- **decided: apt for others, Nix for me.** My PATH has Nix's folders before
  /usr/bin (Nix's version wins, apt's is the fallback for what Nix doesn't
  have). Login shell stays bash (no /etc/shells edit; still works if Nix
  breaks); bash hands over to Nix's zsh. Commands run over SSH without a
  shell (`ssh host git ...`, rsync, scp) get Nix's PATH too. `sudo` keeps
  root's PATH (apt's tools).
- **decided: updating the four**: `deploy.sh` detects a machine without
  NixOS and does a Home Manager deploy (fetch its
  ~/.config/nixconfig-machine, build here, copy, activate; no sudo);
  several addresses in one call. Or `rebuild --pull` on each.
- **decided: the carry-in shell**: `nix run github:RubenMovsesyan/NixConfig#shell`:
  my zsh and tools on any machine with Nix, without changing its home
  (a home of its own in ~/.cache/nixconfig-shell; the dotfiles are the
  repo at that commit, not live). For shared accounts and borrowed
  machines.
- The Nix store is readable by every user: name and email in generated
  files are visible to the other users on a shared machine; secrets never
  go through Nix.
- Nix's installer itself adds a few lines to the system's shell files
  (/etc/bash.bashrc, /etc/zsh/zshrc, /etc/profile.d): every user gets
  the `nix` commands on PATH (nothing of apt's is shadowed: the default
  profile holds only Nix itself). That's the one system-wide change.
- **built 2026-12-21**: home/generic-linux.nix, home/standalone.nix,
  home/carry.nix; bootstrap.sh's three kinds; `rebuild`, `nixos-local`
  and `deploy.sh` for other distros. Tested in an Ubuntu 24.04 cloud
  image VM (a second user, apt packages, an installer's PATH line).
- **decided 2026-12-21: programs from outside Nix by full path**
  (`my.programs`, replaces `my.extraPath`): each listed program is linked
  into my profile (after Nix's; links hold only the path, so the tool's own
  updates need no rebuild); never a whole folder. `~/.local/bin` is no
  longer on PATH anywhere (installers drop anything there): my scripts are
  a package of links into the repo (home/scripts.nix), still live.
  Bootstrap (Mac, other distros) lists the programs the old PATH had and
  offers to keep them, in ~/.nixos-local/home/programs.nix (my own
  folder, not settings.nix, which holds bootstrap's machine answers).

## Update reminders (decided 2026-12-22)

Many machines run this config; each should remind me when it's out of
date, without updating by itself.

- **decided: three states**, each with its fix: *behind* GitHub (`git
  pull`), *not rebuilt* (the running build is from an older commit than
  the checkout: rebuild), *unpushed* (commits here not on GitHub: push).
  Every build records its commit (`self.rev`, or `dirtyRev`) in
  ~/.local/state/nixconfig/built-revision.
- **decided: one checker, `nixconfig-status`**: `git fetch` of main (the
  checkout's files and branch untouched; a timeout; offline keeps the last
  answer), writes ~/.cache/nixconfig/status (counts + each commit's hash
  and message). The terminal and the bar only read that file.
- **decided: one updater, `nixconfig-update`**: does what the state needs,
  in order: pull (fast-forward), rebuild, push. Behind and unpushed at once
  (diverged): stops and says so.
- **decided: terminal**: every new interactive shell shows, when there's
  something to do, ASCII art of a refresh arrow with the commits listed to
  its right (hash + message, marked by state), "⋮ N more" when they don't
  fit; then starts a check in the background (detached; skipped if the
  last one is under 15 minutes old). Every machine (NixOS, Mac, Ubuntu);
  not the carry-in shell.
- **decided: the bar (NixOS)**: an icon right of the clock while there's
  something to do (tooltip: the commits); Quickshell checks at startup and
  every 60 minutes, and follows the status file (a shell's check shows at
  once); no daemon or timer unit. Click: a floating terminal (like btop's)
  runs `nixconfig-update`, closes when it succeeded, stays open on an
  error. One notification per new set of commits from GitHub (not for
  "not rebuilt"/"unpushed": those follow every commit made here).

### Staying awake (built 2026-12-31)
The screen dimmed, locked and went off during a Steam game or a YouTube
video: only the mouse and keyboard reset the idle timers.
- **found**: Steam ("Playing a game", "User/Controller Activity") and Zen
  ("Playing video") ask over D-Bus (org.freedesktop.ScreenSaver). hypridle
  owned that name and counted the requests for its own listeners (we have
  none); the bar's idle timers (Quickshell IdleMonitor, respectInhibitors)
  only see Wayland idle inhibitors.
- **built**: `screensaver-bridge` (home/screensaver-bridge.py, a user
  service): owns org.freedesktop.ScreenSaver and turns each request into a
  logind "idle" inhibitor (`systemd-inhibit --list` shows them); an app
  that quits without letting go loses them. hypridle:
  `ignore_dbus_inhibit`. Not the nixpkgs `inhibridge`: it never drops the
  requests of an app that crashed.
- **built**: power/Power.qml watches logind's inhibitors (`gdbus monitor`
  on BlockInhibited) and pauses dim, lock, screen off and suspend while any
  "idle" one is held; the display icon's tooltip lists them. Also works
  for `systemd-inhibit --what=idle <command>` from a terminal.
- **built**: any fullscreen window keeps the screen awake (Hyprland's
  `idle_inhibit = "fullscreen"` rule, hypr/windows.lua): games through
  Proton often never ask.
- **built**: the keep-awake switch is saved (power.json): on stays on across
  logins until switched off.
- **built**: the cup mark is on the display icon (with the switch), not
  the battery; the display icon's tooltip says what keeps it awake.
