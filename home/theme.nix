# Theme: one of the folders in home/themes, applied to every app that has a
# file for it. Switching = change `my.theme` and rebuild. (Theming is still a
# point of interest: Stylix vs this; see NOTES.md.)
{ config, lib, pkgs, live, ... }:

let
  theme = config.my.theme;
  dir = "themes/${theme}"; # inside home/, for `live`

  # builtins.readFile reads a file at build time; builtins.replaceStrings
  # swaps placeholders: (list of what to find) (list of replacements) text.
  makoColors = lib.removeSuffix "\n" (builtins.readFile ./${dir}/mako/colors);
  criticalBorder = lib.findFirst (lib.hasPrefix "border-color=") ""
    (lib.splitString "\n" makoColors);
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
      "waybar/current_theme.css".source = live "${dir}/waybar/theme.css";
      "swayosd/current_theme.css".source = live "${dir}/swayosd/theme.css";
      "gtk-3.0/settings.ini".source = live "${dir}/gtk/settings.ini";
      "gtk-4.0/settings.ini".source = live "${dir}/gtk/settings.ini";
      "walker/themes/${theme}".source = live "${dir}/walker";

      # These two need the theme filled in, so they are generated.
      "mako/config".text = builtins.replaceStrings
        [ "@COLORS@" "@CRITICAL_BORDER@" ]
        [ makoColors criticalBorder ]
        (builtins.readFile ./config/mako/config.in);
      "walker/config.toml".text = builtins.replaceStrings
        [ "@THEME@" ] [ theme ]
        (builtins.readFile ./config/walker/config.toml.in);
    };

    # Themes (and later their wallpapers) for random-bg.sh, and the theme name.
    xdg.dataFile."dotfiles/themes".source = live "themes";
    xdg.dataFile."dotfiles/current_theme".text = theme;

    # Dark or light for GTK4/libadwaita apps, from the theme's gtk settings.
    dconf.settings."org/gnome/desktop/interface".color-scheme =
      if lib.hasInfix "gtk-application-prefer-dark-theme=1"
        (builtins.readFile ./${dir}/gtk/settings.ini)
      then "prefer-dark" else "default";
  };
}
