# Applying, checking and undoing changes

All `rebuild` forms and `nixos-rebuild switch/boot/test` use sudo: **ask
the user first**, naming the command.

## Before applying

```sh
cd "$NIXCONFIG"
git status                       # new files must be git-added to be seen
nix flake check                  # every configuration evaluates and builds checks
nixos-rebuild build --flake .#machine --override-input machine path:/etc/nixos
nix store diff-closures /run/current-system ./result   # what would change
```

`nixos-rebuild build` needs no sudo; it leaves `./result` (delete it after).

## Applying

| Command | Effect |
|---|---|
| `rebuild test` | active now; the old system boots next time. Use for risky changes (display, network, boot) |
| `rebuild` | switch: active now and the boot default |
| `rebuild boot` | boot default only: for kernel/driver changes |
| `rebuild dry-build` | only lists what would be built or downloaded |
| `rebuild --pull [action]` | `git pull --ff-only` the checkout first (the newest config from GitHub), then as above |
| `nixconfig-update` | whatever is out of date, in order: pull (if GitHub has new commits), rebuild (if the running build isn't from the checkout's commit), push (unpushed commits). `nixconfig-status` shows what is (each new shell and the bar's icon by the clock show it too) |

Home Manager runs as part of the rebuild (it's a NixOS module here); there
is no separate `home-manager switch`.

After a switch, programs that read their config once may need a restart:
`hyprctl reload`, `systemctl --user restart walker`, Quickshell reloads
itself on file changes (`qs ipc call theme reload` for the theme).

## When something goes wrong

- Failed build: nothing changed. Read the first `error:` lines; `--show-trace`
  gives the evaluation path. See the **diagnose** skill.
- Bad but booted: `sudo nixos-rebuild switch --rollback` (ask), or pick an
  older generation in the Limine boot menu.
- List generations: `nixos-rebuild list-generations` (no sudo).
- The repo side: `git -C "$NIXCONFIG" diff` / `git restore <file>`.

Generations keep old systems bootable; deleting them (`nix-collect-garbage
-d`, `sudo nix-collect-garbage --delete-older-than ...`) removes that safety
net: only when the user asks.
