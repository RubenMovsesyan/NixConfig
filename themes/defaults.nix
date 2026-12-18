# Everything a theme can set, with the values every theme starts from.
# A theme (themes/<name>/default.nix) only writes what it changes; the two
# are merged with lib.recursiveUpdate (modules/desktop/theme.nix), so a theme
# can change one font size without repeating the rest.
#
# To try something in one theme, copy the line into that theme's file and
# change it there. To change it for every theme, change it here.
#
# This file is a function: Nix calls it with `pkgs` (for font and cursor
# packages). `{ pkgs, ... }:` takes pkgs out of the set it's given.
{ pkgs, ... }:

{
  # "dark" or "light": GTK/Qt apps, the dark-mode setting apps ask for.
  polarity = "dark";

  # The 16 colours, in the base16 standard: every app Stylix themes reads
  # these slots, each with a fixed role. Each theme sets all 16.
  #   base00 background         base08 "red": errors, the border's 2nd colour
  #   base01 surfaces (popups)  base09 "orange": warnings, the prompt's errors
  #   base02 selection          base0A "yellow": highlights (Quickshell: warm)
  #   base03 comments, muted    base0B "green"
  #   base04 dimmer text        base0C "cyan" (Quickshell: teal)
  #   base05 text               base0D THE ACCENT (borders, buttons, links)
  #   base06 brighter text      base0E "magenta" (Quickshell: purple)
  #   base07 brightest text     base0F a second accent (Quickshell: blue)
  # The names in quotes are base16's; our themes are mostly one hue, so the
  # slots hold their roles rather than those literal colours.
  colors = { };

  # The theme's wallpaper (a file next to its default.nix). Also the boot
  # menu's background.
  wallpaper = null;

  fonts = {
    # name = the font's family name (`fc-list : family` lists them);
    # package = where it comes from.
    monospace = { name = "CaskaydiaCove Nerd Font Mono"; package = pkgs.nerd-fonts.caskaydia-cove; };
    sansSerif = { name = "DejaVu Sans"; package = pkgs.dejavu_fonts; };
    serif = { name = "DejaVu Serif"; package = pkgs.dejavu_fonts; };
    emoji = { name = "Noto Color Emoji"; package = pkgs.noto-fonts-color-emoji; };
    # In points. applications: GTK/Qt apps; desktop: window titles, the
    # lock screen; popups: notifications; terminal: foot.
    sizes = { applications = 11; desktop = 10; popups = 10; terminal = 11; };
  };

  cursor = { package = pkgs.adwaita-icon-theme; name = "Adwaita"; size = 24; };

  # Icons in apps (GTK/Qt): the theme names inside the package, for dark
  # and light themes.
  icons = { package = pkgs.adwaita-icon-theme; dark = "Adwaita"; light = "Adwaita"; };

  # 1.0 = solid. applications: GTK/Qt windows; terminal: foot's background;
  # desktop: bars/backgrounds Stylix draws; popups: notifications.
  opacity = { applications = 1.0; terminal = 1.0; desktop = 1.0; popups = 1.0; };

  # The rest is ours (Stylix has nothing for it): read by home/theming/.
  look = {
    # Hyprland (home/theming/hyprland.nix)
    gaps = { inner = 3; outer = 5; }; # pixels between windows / to the edge
    rounding = 0; # window corners, pixels
    # The window border: a gradient through these colours (a slot name or
    # a hex code), at this angle.
    border = { width = 1; colors = [ "base0D" "base08" ]; angle = 45; };
    # Window animations: one of the styles in home/theming/hyprland.nix
    # ("snappy", "none").
    animations = "snappy";

    # Quickshell (home/theming/quickshell.nix)
    bar = {
      height = 26; # pixels
      fontSize = 12; # pixels (the bar's text and icons)
      opacity = 0.0; # bar background: 0 = see-through, 1 = solid
    };
    # How Quickshell's clock pill and notification popups slide in: an
    # easing curve (QML's Easing names, e.g. "OutCubic", or "OutBack" to
    # overshoot a little) and how long each takes, in ms.
    slide = { easing = "OutCubic"; pill = 320; popups = 220; };
  };
}
