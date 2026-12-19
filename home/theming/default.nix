# Theming for my user. Stylix (modules/desktop/theme.nix) already themes
# every app it knows; this folder covers the rest, from the same theme:
#   quickshell.nix  the bar and popups' colours, font, sizes, slide
#   hyprland.nix    gaps, borders, rounding, animations; the lock screen
#   walker.nix      the launcher and menus
# The theme itself is osConfig.my.themeSettings: Home Manager modules see the
# system's configuration as `osConfig`.
{ config, lib, pkgs, osConfig, ... }:

let
  # Stylix's colours as "#rrggbb": base00 ... base0F (it has more, like
  # base00-dec-r; builtins.match keeps the names that are exactly a slot).
  base = lib.filterAttrs (name: _: builtins.match "base0[0-9A-F]" name != null)
    config.lib.stylix.colors.withHashtag;
in
{
  imports = [ ./quickshell.nix ./hyprland.nix ./walker.nix ];

  options.my.palette = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    readOnly = true;
    description = ''
      The theme's colours as "#rrggbb", by slot (base00 ... base0F) and by
      the names our own files use (accent, surface, ...).
    '';
  };

  config = {
    # Our names for the slots (the roles are in themes/defaults.nix).
    # `//` merges two sets.
    my.palette = base // {
      background = base.base00;
      surface = base.base01;
      foreground = base.base05;
      red = base.base08;
      warm = base.base0A;
      green = base.base0B;
      teal = base.base0C;
      accent = base.base0D;
      purple = base.base0E;
      blue = base.base0F;
    };

    # Neovim keeps its own colour scheme (its LazyVim config).
    stylix.targets.neovim.enable = false;

    # The wallpaper (config.stylix.image, from the theme), drawn by swaybg: a
    # small program that just paints a picture on every screen, no GPU
    # needed (hyprpaper, Stylix's choice, crashes without one, as in the VM).
    # A user service, a rebuild with another theme changes its command, so
    # Home Manager restarts it. Not started with the session: until then
    # Hyprland shows the blurred picture (hypr/autostart.lua), and the
    # startup cover (quickshell/startup/) swaps in this one under itself,
    # so the sharp picture doesn't flash first; Hyprland's autostart starts
    # it after 10 s anyway, in case Quickshell doesn't.
    systemd.user.services.wallpaper = {
      Unit = {
        Description = "Wallpaper (swaybg)";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${pkgs.swaybg}/bin/swaybg --image ${config.stylix.image} --mode fill";
        Restart = "on-failure";
      };
    };

    # tmux's config is a live file (home/config/tmux/tmux.conf), so Stylix's
    # colours, which it adds to Home Manager's generated tmux.conf, go to a
    # file of their own that tmux.conf reads.
    xdg.configFile."tmux/theme.conf".text = config.programs.tmux.extraConfig;

    # Dark or light for apps that ask (GTK4/libadwaita, browsers).
    dconf.settings."org/gnome/desktop/interface".color-scheme =
      if osConfig.my.themeSettings.polarity == "light" then "default" else "prefer-dark";
  };
}
