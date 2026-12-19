# The theme for Quickshell (home/config/quickshell/Theme.qml reads it) and
# for scripts that match it (select-area's selection colour):
# ~/.local/share/my-theme/theme.json. A rebuild with another theme restyles
# the bar without restarting it (onChange below).
{ config, pkgs, osConfig, ... }:

let
  look = osConfig.my.themeSettings.look;
in
{
  # builtins.toJSON turns a Nix value into JSON text.
  xdg.dataFile."my-theme/theme.json".text = builtins.toJSON {
    colors = config.my.palette;
    font = config.stylix.fonts.monospace.name;
    # The blurred wallpaper (modules/desktop/startup.nix): the loading
    # cover after login (startup/StartupCover.qml).
    wallpaperBlurred = "${osConfig.my.wallpaperBlurred}";
    inherit (look) bar slide;
  };

  # When the file changes (a theme switch), tell every running Quickshell to
  # read it again (see Theme.qml). onChange runs during the switch, without
  # the desktop's environment: Quickshell lists its running instances under
  # by-pid/, and `qs ipc --pid` reaches one without WAYLAND_DISPLAY.
  # `|| true`: a stale entry or no Quickshell running isn't an error.
  xdg.dataFile."my-theme/theme.json".onChange = ''
    runtime=/run/user/$(id -u)
    for instance in "$runtime"/quickshell/by-pid/*; do
      [ -e "$instance" ] || continue
      XDG_RUNTIME_DIR=$runtime ${pkgs.quickshell}/bin/qs ipc --pid "''${instance##*/}" \
        call theme reload >/dev/null 2>&1 || true
    done
  '';
}
