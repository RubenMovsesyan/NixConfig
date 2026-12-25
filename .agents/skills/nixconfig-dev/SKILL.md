---
name: nixconfig-dev
description: >
  Working on this NixOS configuration repository itself: adding features,
  modules, options, scripts, bar widgets or skills; the workflow (NOTES.md
  first, VM test, deploy to the laptop, commit); the privacy rules for this
  public repo; and how machines, bootstrap.sh and deploy.sh fit together.
  Use for any change to files in this repo.
---

# Developing this config

Read `AGENTS.md` (the repo's rules and layout) first; this is the working
method on top of it. The owner is learning NixOS: explain Nix concepts as
they come up and keep the explanatory comments in `.nix` files.

## Workflow

1. **Discuss, then record**: a feature is talked through and its decisions
   written in `NOTES.md` (decided / open / later) before it is built.
2. **Build** it, keeping `README.md`, `AGENTS.md` and `NOTES.md` in step.
3. **Check**: `nix flake check` (evaluates every configuration, checks the
   skills' frontmatter).
4. **VM**: the vm-testing skill. Look at visible changes (screenshots).
5. **Laptop**: `./deploy.sh <user>@<address> [test]` builds here with the
   laptop's own `/etc/nixos` (fetched over SSH), copies, activates, and
   pushes the repo to the laptop's checkout. Check over SSH. Never pull and
   build on the laptop.
6. **Commit** every change on `main`, staging files **by name** (never
   `git add -A`: machine-local files like `home/config/nvim/lazyvim.json`
   stay untracked). New files must be added before a build sees them.
7. **Push** every commit (`git push`) straight away. The owner updates
   the other machines with `rebuild --pull` (git pull, then rebuild), so
   an unpushed commit never reaches them.

## Privacy: the repo is public

Never commit: serial numbers, monitor descriptions with serials, IP/MAC
addresses, emails, hardware reports, hostnames of real machines, keys.
Those live on the machine:

- `/etc/nixos/` (hardware-configuration.nix, facter.json, settings.nix
  with hostname and `my.*` answers, e.g. `my.git.email`)
- `~/.local/state/hypr/monitors.lua` (monitor rules, from the Displays popup)
- runtime state (WirePlumber, NetworkManager, Quickshell's json files)

Commits use the GitHub noreply address (repo git config). `grep` a diff
for addresses and serials before committing anything machine-related.

## How machines fit

- `flake.nix`: `mkHost` gives every machine the same modules;
  `nixosConfigurations.machine` takes its folder from the `machine` input
  (an empty stand-in, `machine/`), overridden with
  `--override-input machine path:/etc/nixos` (`home/bin/rebuild`,
  `deploy.sh`). `vm` needs no folder.
- The Mac: `mkMac` / `homeConfigurations.mac`, Home Manager only
  (`home/default.nix` + `home/darwin.nix`; Linux gets `home/linux.nix`).
  Its folder is `~/.config/nixconfig-machine`. Values a home module needs
  from the machine (user, git email, theme) are Home Manager options in
  `home/my.nix`, not `osConfig` (null on the Mac). Check a change to
  `home/` on both: on the Mac, `nix build
  .#homeConfigurations.mac.activationPackage`; NixOS as usual. Mac changes
  can't be tested in the VM.
- A per-machine choice: a `my.*` option (common case as default) in the
  module that uses it + a question in `bootstrap.sh`'s QUESTIONS section.
- Hardware is detected (facter report, battery at runtime), not asked.
- `bootstrap.sh` (curl | bash, `nix run .#bootstrap`, or from a clone):
  clones to `~/.local/share/nixconfig`, asks the questions, writes
  `/etc/nixos/settings.nix` + `facter.json`, builds, sets the push URL to
  SSH. Test it in the VM with `NIXCONFIG_URL=/mnt/nixconfig
  NIXCONFIG_REPO=/tmp/x NIXCONFIG_MACHINE=/tmp/y BOOTSTRAP_ACTION=dry-build`.
- Without NixOS (`bootstrap.sh` detects which): the Mac
  (`homeConfigurations.mac`) and other Linux distros
  (`homeConfigurations.linux`, home/generic-linux.nix) are Home Manager
  only, with their own folder in `~/.config/nixconfig-machine`. Shared
  parts in home/standalone.nix (Stylix for terminal programs only: other
  users' desktops must not change). `rebuild` and `deploy.sh` (several
  addresses) handle all three. Test other distros in an Ubuntu cloud
  image VM (QEMU, cloud-init user), never first on the servers.
- The carry-in shell (`nix run .#shell`, home/carry.nix): the home
  modules built for a placeholder home, copied to
  ~/.cache/nixconfig-shell/home at launch.

## Conventions

- Packages: stable in the topic module; unstable in
  `modules/packages/unstable.nix`; a project's flake in `flake.nix` +
  `modules/packages/flake-packages.nix` (with its cache).
- No global language toolchains; templates in `templates/`.
- Key bindings with `my.bind(keys, "Section: what", action)`.
- HM options in Nix (`home/*.nix`); everything else a live file in
  `home/config/` (`live "config/..."`).
- VM-only settings in `modules/vm.nix`.
- System skills: `agents/skills/<name>/` (SKILL.md + topic files), each
  folder linked live. Generated facts go in the `this-machine` skill
  (`home/agents.nix`): never machine data in `agents/skills`. Repo-only
  skills: `.agents/skills/`. The user's own permanent skills, linked on
  every machine: `agents/personal/skills/` (public: no private project
  names).
- Never bump `stateVersion`.
