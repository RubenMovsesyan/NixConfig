# The theme for Quickshell (home/config/quickshell/Theme.qml reads it) and
# for scripts that match it (select-area's selection colour):
# ~/.local/share/my-theme/theme.json. Theme.qml watches the file, so a
# rebuild with another theme restyles the bar without restarting it.
{ config, osConfig, ... }:

let
  look = osConfig.my.themeSettings.look;
in
{
  # builtins.toJSON turns a Nix value into JSON text.
  xdg.dataFile."my-theme/theme.json".text = builtins.toJSON {
    colors = config.my.palette;
    font = config.stylix.fonts.monospace.name;
    inherit (look) bar slide;
  };
}
