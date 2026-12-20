# Loading a theme, shared by the two places that set Stylix up:
# modules/desktop/theme.nix (NixOS: Stylix for the system, and through it
# for my user) and home/darwin.nix (the Mac: Home Manager only, so Stylix's
# Home Manager module directly).
#
# A plain function, not a module: `import ./load.nix { inherit lib pkgs; }`
# gives the set below.
{ lib, pkgs }:

rec {
  # builtins.readDir ./. gives { dune = "directory"; "defaults.nix" =
  # "regular"; ... }: the folders are the themes.
  names = builtins.attrNames
    (lib.filterAttrs (name: type: type == "directory") (builtins.readDir ./.));

  # The theme called `name`: defaults.nix with the theme's own file merged
  # over it. Both files are functions of { pkgs }, so
  # `import file { inherit pkgs; }` calls them. lib.recursiveUpdate merges
  # nested sets: the theme's look.border.colors replaces only that, keeping
  # look.border.width.
  load = name: lib.recursiveUpdate
    (import ./defaults.nix { inherit pkgs; })
    (import ./${name} { inherit pkgs; });

  # Stylix's settings for a loaded theme: the same for the NixOS and the
  # Home Manager module.
  stylix = theme: {
    enable = true;
    # A scheme can be a file or, as here, a set of base00..base0F.
    base16Scheme = theme.colors // { scheme = theme.name; author = "NixConfig"; };
    image = theme.wallpaper;
    polarity = theme.polarity;
    # `inherit (theme) fonts;` is short for `fonts = theme.fonts;`.
    inherit (theme) fonts cursor opacity;
    icons = theme.icons // { enable = true; };
  };
}
