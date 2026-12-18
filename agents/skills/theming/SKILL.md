---
name: theming
description: >
  The look of this machine: switching the theme, making a new theme from a
  mood, a palette or a wallpaper, and changing colours, fonts, sizes,
  cursor, icons, opacity, gaps, borders, rounding, animations, the bar's
  height or transparency, the wallpaper or the boot menu's background. Use
  for any request about colours or appearance, including "make it look
  like ...". Not for one app's non-visual settings.
---

# Themes

One theme styles everything: Stylix themes GTK/Qt apps, foot, btop, yazi,
starship, zathura, mpv, tmux, the console and the Limine boot menu; our own
code (`home/theming/`) themes Hyprland (borders, gaps, animations, lock
screen), Quickshell (the bar, via `theme.json`) and Walker. Neovim keeps its
own colour scheme.

The current theme and its colours: `~/.agents/skills/this-machine/theme.md`
(generated at the last rebuild).

## Files

```
$NIXCONFIG/themes/
  defaults.nix          EVERY setting a theme can have, with comments: the
                        values all themes start from (fonts, sizes, cursor,
                        icons, opacity, gaps, border, animations, bar, slide)
  <name>/default.nix    one theme: name, wallpaper, the 16 colours, and only
                        the settings it changes (merged over defaults.nix)
  <name>/wallpaper.*    its wallpaper (also the boot menu background)
```

The folder name is the theme's id; `my.theme` must be one of them (a typo
fails the build with the list).

## The 16 colours (base16, by role)

Hex without `#`. Our themes are mostly one hue, so slots hold **roles**:

| Slot | Role | Slot | Role |
|---|---|---|---|
| base00 | background | base08 | "red": errors, the border's 2nd colour |
| base01 | surfaces (popups) | base09 | "orange": warnings |
| base02 | selection | base0A | warm highlight |
| base03 | comments, muted | base0B | "green": success |
| base04 | dim text | base0C | teal |
| base05 | text | base0D | **the accent** (borders, buttons, links) |
| base06 | bright text | base0E | purple |
| base07 | brightest text | base0F | second accent (blue) |

Keep text readable: base05 on base00 should have strong contrast; base03
must stay visible on base00 and base01. Dark themes: base00 darkest,
base07 lightest (set `polarity = "light"` and invert for a light theme).

## Making a theme

1. `mkdir $NIXCONFIG/themes/<id>` (lowercase, `_` between words).
2. Write `default.nix` like an existing theme (copy
   `themes/delicate_unity/default.nix`): `name`, `wallpaper = ./wallpaper.jpg;`,
   all 16 `colors`, plus any setting from `defaults.nix` to change.
3. Wallpaper: the highest resolution available, matching the palette.
   From a wallpaper, derive the palette from its colours (e.g.
   `nix shell nixpkgs#imagemagick -c magick wall.jpg -resize 100x100 -colors 16 -unique-colors txt:`),
   then assign them to roles above, not in the order found.
4. `git add themes/<id>` (a flake only sees tracked files), then
   `nix flake check` or build (nixos-system skill).

Try a theme without changing this machine's setting (no sudo):

```sh
cd "$NIXCONFIG" && nix build --impure --expr '((builtins.getFlake (toString ./.)).nixosConfigurations.vm.extendModules { modules = [{ my.theme = "<id>"; }]; }).config.system.build.vm'
./result/bin/run-vm-vm
```

## Switching theme

Set `my.theme = "<id>";` in `/etc/nixos/settings.nix` and `rebuild`:
both need sudo, so **ask the user**. A switch restyles everything live
(Walker restarts, the bar reloads its theme); GTK apps already open may
need reopening; the boot menu changes at the next boot.

## Changing one setting

- For every theme: edit `themes/defaults.nix`.
- For one theme: copy the line into that theme's `default.nix`.
- Something no theme setting covers yet (a new app's colours): add a
  setting to `defaults.nix` with a comment, read it in `home/theming/` via
  `osConfig.my.themeSettings`, or use `config.my.palette.<slot>` (hex with
  `#`) in Home Manager. Never hard-code a colour in a config file.
