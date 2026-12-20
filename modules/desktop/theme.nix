# The theme: one of the folders in themes/ (repo root), given to Stylix,
# which themes every app it knows: GTK and Qt apps, foot, btop, yazi,
# Zathura, mpv, the cursor, fonts, the console and the Limine boot menu,
# for the system and (through Home Manager) for my user. What Stylix doesn't
# know (Quickshell, Hyprland's look, Walker, the lock screen) is generated
# from the same colours in home/theming/.
#
# Switching theme: set `my.theme` (in the machine's /etc/nixos/settings.nix) and
# rebuild.
{ config, lib, pkgs, inputs, ... }:

let
  # themes/load.nix: the theme names, loading one (defaults.nix + the
  # theme's own file), and Stylix's settings for it. Shared with the Mac
  # (home/darwin.nix).
  themes = import ../../themes/load.nix { inherit lib pkgs; };
  theme = themes.load config.my.theme;
in
{
  # Stylix's NixOS module. It also adds its Home Manager module to my user
  # (it sees Home Manager is in use), so home modules get the same theme.
  imports = [ inputs.stylix.nixosModules.stylix ];

  options.my = {
    theme = lib.mkOption {
      type = lib.types.enum themes.names;
      default = "dune";
      description = "The theme every app uses: a folder in themes/.";
    };
    # The loaded theme, for system modules (startup.nix). Home Manager has
    # its own copy, from the same my.theme (home/my.nix).
    # readOnly: set here only; internal: left out of documentation.
    themeSettings = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      internal = true;
    };
  };

  config = {
    my.themeSettings = theme;

    stylix = themes.stylix theme;
  };
}
