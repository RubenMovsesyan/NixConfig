# Theme: one of the folders in home/themes, applied to every app that has a
# file for it. Switching = change `my.theme` and rebuild. (Theming is still a
# point of interest: Stylix vs this; see NOTES.md.)
{ config, lib, pkgs, live, ... }:

let
  theme = config.my.theme;
  dir = "themes/${theme}"; # inside home/, for `live`

  # The theme's colors as { background = "#0d0b05"; accent = ...; }, read from
  # its waybar/theme.css lines like `@define-color accent #c9900f;`.
  # builtins.match returns the regex groups as a list, or null if no match.
  colors = lib.listToAttrs (lib.concatMap
    (line:
      let m = builtins.match "@define-color ([a-z_]+) (#[0-9a-fA-F]+);.*" line;
      in lib.optional (m != null) (lib.nameValuePair (lib.elemAt m 0) (lib.elemAt m 1)))
    (lib.splitString "\n" (builtins.readFile ./${dir}/waybar/theme.css)));
  # The theme's font, from its Hyprland file's `$font = ...` line.
  font = lib.findFirst (f: f != null) "monospace" (map
    (line: let m = builtins.match "\\$font = (.*)" line; in if m == null then null else lib.head m)
    (lib.splitString "\n" (builtins.readFile ./${dir}/hyprland/lookandfeel.conf)));
in
{
  options.my.theme = lib.mkOption {
    # One of the folder names in home/themes.
    type = lib.types.enum (builtins.attrNames (builtins.readDir ./themes));
    default = "dune";
    description = "The theme every app uses.";
  };

  config = {
    xdg.configFile = {
      "starship.toml".source = live "${dir}/starship.toml";
      "yazi/theme.toml".source = live "${dir}/yazi/theme.toml";
      "btop/themes/current.theme".source = live "${dir}/btop/theme.theme";
      "hypr/current_theme.lua".source = live "${dir}/hyprland/lookandfeel.lua";
      "hypr/current_theme.conf".source = live "${dir}/hyprland/lookandfeel.conf";
      "gtk-3.0/settings.ini".source = live "${dir}/gtk/settings.ini";
      "gtk-4.0/settings.ini".source = live "${dir}/gtk/settings.ini";
      "walker/themes/${theme}".source = live "${dir}/walker";

      # This one needs the theme filled in, so it is generated.
      # builtins.replaceStrings swaps placeholders:
      # (list of what to find) (list of replacements) text.
      "walker/config.toml".text = builtins.replaceStrings
        [ "@THEME@" ] [ theme ]
        (builtins.readFile ./config/walker/config.toml.in);
    };


    # The colors and font for the lock screen (home/config/hypr/hyprlock.conf
    # sources this), as hyprlang variables: `$accent = rgb(c9900f)`.
    # In a Nix string `$${` is a literal "${", so a "$" right before an
    # interpolation is written `\$`.
    # lib.mapAttrsToList turns { name = value; } into a list, one per entry.
    xdg.configFile."hypr/hyprlock-theme.conf".text = lib.concatStringsSep "\n" (
      [ "$font = ${font}" ]
      ++ lib.mapAttrsToList (name: hex: "\$${name} = rgb(${lib.removePrefix "#" hex})") colors
    ) + "\n";

    # The colors for Quickshell (home/config/quickshell/Theme.qml reads them).
    # builtins.toJSON turns a Nix value into JSON text.
    xdg.dataFile."my-theme/colors.json".text = builtins.toJSON colors;

    # Zathura (the PDF viewer, home/apps.nix) in the theme's colors. `with
    # colors;` makes background, accent, ... usable without `colors.` in
    # front. Pages stay as they are; Ctrl+R recolors them to these too.
    programs.zathura.options = with colors; {
      default-bg = background;
      default-fg = foreground;
      statusbar-bg = surface;
      statusbar-fg = foreground;
      inputbar-bg = background;
      inputbar-fg = foreground;
      notification-bg = surface;
      notification-fg = foreground;
      notification-error-bg = red;
      notification-error-fg = background;
      notification-warning-bg = warm;
      notification-warning-fg = background;
      highlight-color = accent; # search matches
      highlight-active-color = warm;
      completion-bg = surface;
      completion-fg = foreground;
      completion-highlight-bg = accent;
      completion-highlight-fg = background;
      index-bg = background;
      index-fg = foreground;
      index-active-bg = accent;
      index-active-fg = background;
      recolor-lightcolor = background;
      recolor-darkcolor = foreground;
    };

    # Dark or light for GTK4/libadwaita apps, from the theme's gtk settings.
    dconf.settings."org/gnome/desktop/interface".color-scheme =
      if lib.hasInfix "gtk-application-prefer-dark-theme=1"
        (builtins.readFile ./${dir}/gtk/settings.ini)
      then "prefer-dark" else "default";
  };
}
