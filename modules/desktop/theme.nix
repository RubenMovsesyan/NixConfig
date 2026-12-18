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
  # builtins.readDir ../../themes gives { dune = "directory";
  # "defaults.nix" = "regular"; ... }: the folders are the themes.
  themeNames = builtins.attrNames
    (lib.filterAttrs (name: type: type == "directory") (builtins.readDir ../../themes));

  # The chosen theme: defaults.nix with the theme's own file merged over it.
  # Both files are functions of { pkgs }, so `import file { inherit pkgs; }`
  # calls them. lib.recursiveUpdate merges nested sets: the theme's
  # look.border.colors replaces only that, keeping look.border.width.
  theme = lib.recursiveUpdate
    (import ../../themes/defaults.nix { inherit pkgs; })
    (import ../../themes/${config.my.theme} { inherit pkgs; });
in
{
  # Stylix's NixOS module. It also adds its Home Manager module to my user
  # (it sees Home Manager is in use), so home modules get the same theme.
  imports = [ inputs.stylix.nixosModules.stylix ];

  options.my = {
    theme = lib.mkOption {
      type = lib.types.enum themeNames;
      default = "dune";
      description = "The theme every app uses: a folder in themes/.";
    };
    # The merged theme, for home/theming/ to read (as osConfig.my.themeSettings:
    # Home Manager modules see the system's config as `osConfig`).
    # readOnly: set here only; internal: left out of documentation.
    themeSettings = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      internal = true;
    };
  };

  config = {
    my.themeSettings = theme;

    stylix = {
      enable = true;
      # A scheme can be a file or, as here, a set of base00..base0F.
      base16Scheme = theme.colors // { scheme = theme.name; author = "NixConfig"; };
      image = theme.wallpaper;
      polarity = theme.polarity;
      # `inherit (theme) fonts;` is short for `fonts = theme.fonts;`.
      inherit (theme) fonts cursor opacity;
      icons = theme.icons // { enable = true; };
    };
  };
}
