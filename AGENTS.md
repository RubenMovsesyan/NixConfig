# AGENTS.md

Ruben's NixOS configuration, as a flake; his Mac and his work's Ubuntu
servers use its Home Manager part (dotfiles, project environments).
Ruben is learning NixOS and the Nix language while building it: explain
Nix concepts as they come up, and keep the explanatory comments in the
`.nix` files.

## Layout

```
flake.nix                    inputs, binary caches, mkHost, vm + machine,
                             mkHome: mkMac + homeConfigurations.mac (the
                             Mac), mkLinux + .linux (other distros), the
                             carry-in shell (packages/apps .shell), the
                             bootstrap app, templates
bootstrap.sh                 set up a machine with this config: detects NixOS,
                             macOS or another Linux; asks first, then works
                             (curl | bash or nix run: it clones the repo)
deploy.sh                    build machines here, switch them over SSH
                             (NixOS: the system; other distros: Home Manager)
flake.lock                   exact pinned versions of every input
NOTES.md                     features wanted: decided / open / later. The plan.
README.md                    commands: VM testing, installing, updating

modules/                     NixOS (system-wide). default.nix lists them all.
  system/                    nix, locale, users, home-manager, hardware,
                             disks-by-label (disks when a machine has no
                             installer hardware file),
                             kernel (+ Limine), nvidia, machine-local
                             (/etc/nixos/local), laptop, peripherals,
                             networking, security, agents (the my.* options
                             written out for the skills)
  desktop/                   Hyprland, portals, audio, fonts, everyday apps,
                             theme.nix (my.theme -> Stylix), startup.nix
                             (blurred wallpaper: Limine, Plymouth splash,
                             greetd + greeter/ (its Quickshell login screen))
  packages/unstable.nix      packages from nixos-unstable (pkgs.unstable.<name>)
  packages/flake-packages.nix  packages from projects' own flakes + their caches
  optional/                  gaming, creative, virtualisation (switchable groups)
  vm.nix                     settings used only in VM builds

home/                        Home Manager (my user). default.nix: what every
                             machine shares; linux.nix: the Linux desktop
                             (theming, desktop, apps, folders, zen);
                             darwin.nix: the Mac's own (Ghostty,
                             AeroSpace, Homebrew on PATH);
                             generic-linux.nix: another distro (bash hands
                             over to Nix's zsh, Nix's PATH first);
                             standalone.nix: what those two and the carry-in
                             shell share (Stylix for the terminal only);
                             carry.nix: the carry-in shell
  my.nix                     my.user.*, my.git.email, my.theme as Home
                             Manager options (NixOS passes its values in)
  theme.nix                  theme settings for every machine
  shell.nix dev.nix git.nix desktop.nix scripts.nix
  screensaver-bridge.py      apps asking to stay awake (D-Bus) -> logind idle
                             inhibitors, which the bar's idle timers respect
  theming/                   what Stylix doesn't theme, from the same theme:
                             Quickshell (theme.json), Hyprland's look + lock
                             screen, Walker; the wallpaper (swaybg)
  apps.nix                   viewers/players + which app opens what (mimeapps)
  agents.nix                 links each agents/skills and
                             agents/personal/skills folder into
                             ~/.agents/skills and ~/.claude/skills, and makes
                             the generated `this-machine` skill; rtk
  skills.nix skills.py       the `skills` command: skills and plugins from
                             other repos (my.skills.repos, per machine),
                             drafts in ~/SkillSandbox
  folders.nix                Documents Downloads Pictures Videos Projects
                             Scratch Games (xdg.userDirs) + sidebar bookmarks
  zen.nix                    Zen browser via its flake's HM module: profile
                             "default", keyboard shortcuts
  config/                    plain config files, linked LIVE into ~/.config
    aerospace/               the Mac's window manager (~/.aerospace.toml)
    quickshell/              the bar and widgets (QML): shell.qml, Theme.qml
                             (colours etc. from theming/'s theme.json), bar/,
                             ui/ (shared popup window + controls),
                             network/, bluetooth/, audio/, power/, display/
                             (popup + shared state: Net, Bt, Audio, Power,
                             Display: screens, night light, the lid;
                             Monitors + DisplaySettings: the Displays
                             popup, resolution/scale/arrangement), osd/ (volume and
                             brightness popup; media keys call `qs ipc`),
                             fingerprint/ (Fingerprints dialog, a normal window;
                             its launcher entry only where there's a reader),
                             notifications/ (the notification service:
                             popups, history panel behind the bar's bell,
                             app rules, do-not-disturb, sounds), status/
                             (our own short messages: a pill from the clock),
                             drives/ (removable drives: mount, open, eject),
                             update/ (config out of date: the icon by the
                             clock, from home/bin/nixconfig-status),
                             capture/ (screenshot/recording/text menu,
                             thumbnail; the work is done by home/bin/
                             screenshot, record and screen-text),
                             startup/ (the lock at boot and the loading
                             cover after login; lines.txt, the splash's
                             loading lines)
  bin/                       my scripts, on PATH as links to these files
                             (home/scripts.nix: live; ~/.local/bin isn't on PATH)
  dotfiles.sh                the `dotfiles` command (edit/save/revert)

machine/                     empty stand-in for a machine's own folder,
                             which stays on the machine: /etc/nixos
themes/                      load.nix (loads a theme, Stylix's settings;
                             NixOS and the Mac), defaults.nix (everything a theme can set) +
                             <name>/default.nix (16 base16 colours, anything
                             it changes) + its wallpaper
templates/{cpp,python,rust}  project environment templates (nix flake init -t)
agents/                      agent skills that come with the system:
  skills/<name>/             SKILL.md + topic files (nixos-system, software,
                             desktop, shell-ipc, theming, diagnose, projects)
  personal/skills/<name>/    my own permanent skills, not about this system;
                             linked on every machine (Mac-only ones: `macOnly`
                             in home/agents.nix)
  reference.nix              writes the generated files (options, theme, IPC)
  check-skills.sh            frontmatter/link check (nix flake check)
.agents/skills/              skills for working on THIS repo (nixconfig-dev,
                             vm-testing + vmctl.py); .claude/skills links here
```

## How the configuration is organised

- **One configuration for every machine.** `mkHost` in `flake.nix` gives
  every machine the same modules; machines differ only by their own files,
  which stay on the machine in `/etc/nixos` and are **never in this repo**
  (it's public): the installer's `hardware-configuration.nix`, the facter
  report and `settings.nix` (hostname + `my.*` answers to `bootstrap.sh`'s
  questions), and `local/` (the user's own settings for that machine:
  every `local/*.nix` and `local/home/*.nix` is read; owned by the user,
  its own git repo committed by `rebuild`; `~/.nixos-local`; the
  machine-local skill). A machine builds as `.#machine` with
  `--override-input machine path:/etc/nixos` (`home/bin/rebuild`;
  `deploy.sh` fetches the folder over SSH first); `vm` needs none. Nothing
  that identifies a device (serials, monitors, addresses, emails) goes in
  the repo.
- **Runtime state is not configuration.** Monitor layout/scale
  (`~/.local/state/hypr/monitors.lua`, written by the Displays popup,
  machine-local; the repo has only the "best mode, auto scale" fallback), audio devices and volumes
  (WirePlumber), Wi-Fi, Bluetooth, fingerprints and the widgets' own
  settings (Quickshell's json files) stay on the machine.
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
  `my.theme`, `my.user.name`, `my.user.fullName`, `my.git.email`; in Home Manager: `my.apple.bundlePrefix` (Macs), `my.dotfiles.repo`, `my.palette`, `my.skills.repos`). Toggles go there, not in
  comments.
- **Hardware is generic.** Disks come from the installer's generated
  `hardware-configuration.nix` (in the machine's `/etc/nixos`) when it exists (normal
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
- **No user is built in.** The main user is `my.user.name` (the account
  bootstrap.sh runs as); everything that needs it (groups, Home Manager,
  Tailscale) reads `config.my.user.name`, never a literal name. No SSH keys
  in the repo: SSH takes the user's password; keys go in a machine's
  `~/.ssh/authorized_keys`. The VM's user is `user` / `test`.
- **The checkout lives at `~/.local/share/nixconfig`** (`my.dotfiles.repo`,
  `$NIXCONFIG`) on every machine: live dotfiles, scripts and skills link
  into it. bootstrap.sh clones it there (fetch over HTTPS, push over SSH).
- **Agent skills** (`agents/skills/`) describe how to work with the
  system. A change to how something works (a script, an IPC function, a
  rule above) updates the skill that describes it. Generated facts (my.*
  options, theme, IPC) come from `agents/reference.nix` / `home/agents.nix`,
  never written by hand. Agents may do anything except sudo, which needs
  the user's OK.
- **The Mac: Home Manager only** (`homeConfigurations.mac`, no nix-darwin).
  Nix manages my dotfiles, the tools they configure and project
  environments; Homebrew installs everything else, imperatively (apps,
  Claude Code, Codex, other CLIs). A tool whose config the repo owns
  comes from Nix (same `home/` modules as Linux). Its own files stay on it
  in `~/.config/nixconfig-machine` (`settings.nix`, `local/home/*.nix`),
  like `/etc/nixos`. Anything Linux-only goes in `home/linux.nix`'s
  modules or behind `pkgs.stdenv.hostPlatform.isLinux`; the Mac's own in
  `home/darwin.nix`. Each terminal's config is linked only where it's used
  (foot: Linux, Ghostty: Mac). Test Mac changes on the Mac:
  `nix build .#homeConfigurations.mac.activationPackage`, then `rebuild`.
- **Other Linux distros (Ubuntu servers, shared with other users): Home
  Manager only** (`homeConfigurations.linux`), like the Mac. Nix is
  installed system-wide (bootstrap.sh); apt and the system stay as they
  are for everyone; only my home changes. Nix's programs come first on my
  PATH, the distro's after; bash stays the login shell and hands over to
  Nix's zsh. Terminal only unless `my.desktop.enable` (the desktop on
  another distro isn't built yet). Nothing there may change what other
  users or a GNOME session see (Stylix themes only the terminal programs:
  home/standalone.nix). Programs installed outside Nix: by full path in
  `my.programs` (only those, not their folder; ~/.local/bin isn't on PATH).
  Updated with `deploy.sh` from here or `rebuild --pull` there. Test in
  an Ubuntu VM (cloud image) before the servers.
- **The carry-in shell** (`nix run .#shell`, home/carry.nix): the same
  home modules with a home of its own under ~/.cache/nixconfig-shell, for
  machines that aren't set up (shared accounts, borrowed machines). It
  changes nothing in the real home.
- **`system.stateVersion` / `home.stateVersion` are never bumped.**

## Workflow

1. Features are discussed first and recorded in `NOTES.md`, then built
   together, rather than built one at a time.
2. Test every change in a VM before it touches real hardware. Then test on
   the laptop with `./deploy.sh <user>@<laptop>` from the
   desktop: build here, send over SSH, check on the laptop over SSH (don't
   pull/build there):
   ```sh
   nix flake check
   nix run .#nixosConfigurations.vm.config.system.build.vm
   ```
3. Commit after every change, on `main`, and **push it** (`git push`) right
   away: the other machines get it from GitHub with `rebuild --pull`. Keep
   `NOTES.md`, `README.md` and this file in step with the code.

A flake only sees files that git tracks: `git add` new files before building.
