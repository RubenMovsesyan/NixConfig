# Space Gray: Steel grays.
# See themes/dune/default.nix and themes/defaults.nix.
{ ... }:

{
  name = "Space Gray";
  wallpaper = ./wallpaper.png;
  colors = {
    base00 = "131517";
    base01 = "1f2225";
    base02 = "33363a";
    base03 = "63676a";
    base04 = "9aa1a7";
    base05 = "c5cbd0";
    base06 = "ced3d7";
    base07 = "dadee1";
    base08 = "8c5c5c";
    base09 = "b07878";
    base0A = "f0f3f5";
    base0B = "7d858b";
    base0C = "4a8c6a";
    base0D = "d3d9de";
    base0E = "875d87";
    base0F = "5d87a8";
  };

  # The border fades into slate (a hex code, not a slot) instead of base08.
  look.border.colors = [ "base0D" "454b50" ];
}
