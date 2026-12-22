# The repo ($NIXCONFIG)

```
flake.nix               inputs (nixpkgs, home-manager, stylix, ...), mkHost,
                        nixosConfigurations: vm, machine; mkMac,
                        homeConfigurations.mac (the Mac: Home Manager only)
modules/                system-wide (NixOS); default.nix imports them all
  system/               nix, users, kernel + Limine, hardware, nvidia, laptop,
                        networking, security, peripherals
  desktop/              Hyprland, portals, audio, fonts, apps, theme.nix
  packages/             unstable.nix (pkgs.unstable.*), flake-packages.nix
  optional/             gaming, creative, virtualisation (my.* switches)
  vm.nix                VM-only settings
home/                   Home Manager (the user); default.nix: what every
                        machine shares (my.nix: user, git email, theme as
                        Home Manager options); linux.nix: the Linux desktop;
                        darwin.nix: the Mac's own
  *.nix                 shell, dev, git, desktop, apps, scripts
  theming/              theme for what Stylix doesn't cover
  config/<app>/         plain config files, linked LIVE into ~/.config
  bin/                  scripts, on PATH as links to these files (live)
agents/skills/          these skills (each folder linked into
                        ~/.agents/skills and ~/.claude/skills; the
                        generated this-machine skill comes from
                        home/agents.nix)
themes/<name>/          one theme each (theming skill)
templates/              project templates (projects skill)
machine/                empty stand-in; the real one is /etc/nixos
NOTES.md                the plan: features decided / open / later
```

## Live files vs Nix

- A **live** file is a symlink from `~/.config/...` to the repo
  (`live "config/hypr"` in `home/*.nix`). Edit either path: it's the same
  file. Changes apply when the program rereads it, no rebuild.
- A **Nix-made** file (`~/.config/git/config`, `foot.ini`, `starship.toml`,
  anything pointing into `/nix/store`) is read-only. Change the `.nix` that
  writes it and rebuild. To experiment first: `dotfiles edit <file>` makes
  it a writable copy, `dotfiles save` turns the experiment into a note to
  port to Nix, `dotfiles revert` puts the link back.
- `readlink -f <file>` tells which kind a file is.

## This machine's own files: /etc/nixos

Root-owned, never in the repo:

- `hardware-configuration.nix`: from the installer (disks, filesystems).
- `facter.json`: hardware report (drivers; NVIDIA and laptop features are
  detected from it).
- `settings.nix`: hostname and the answers to `bootstrap.sh`'s questions
  (`my.kernel.default`, `my.theme`, `my.git.email`, ...). Any `my.*`
  option can be set here for this machine only.

The repo builds this machine as `.#machine` with
`--override-input machine path:/etc/nixos` (the `rebuild` script does it).

## Adding a per-machine setting

1. Declare `options.my.<name>` in the module that uses it, with the common
   case as default and a description.
2. Add a question for it to the QUESTIONS part of `bootstrap.sh`.
3. On this machine, set it in `/etc/nixos/settings.nix` (sudo: ask).
