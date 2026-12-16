# Desktop session: Hyprland config and the programs it starts. Hyprland's
# config (home/config/hypr) is linked live: edit, save, and Hyprland reloads
# it by itself.
{ lib, pkgs, live, ... }:

let
  # Link every file and folder in home/config/<dir> one by one, instead of
  # the whole folder, so other files can be added next to them (the theme
  # adds hypr/current_theme.lua, for example).
  linkEach = dir: lib.mapAttrs'
    (name: _: lib.nameValuePair "${dir}/${name}" { source = live "config/${dir}/${name}"; })
    (builtins.readDir ./config/${dir});
in
{
  # `//` merges attribute sets (the right side wins on duplicates).
  xdg.configFile = linkEach "hypr" // linkEach "waybar" // linkEach "swayosd" // {
    "foot/foot.ini".source = live "config/foot/foot.ini";
  };

  # Polkit agent: the password dialog when an app asks for admin rights.
  services.hyprpolkitagent.enable = true;

  # Started by Hyprland itself (home/config/hypr/autostart.lua) or by key
  # bindings. Quickshell may replace several of these later.
  home.packages = with pkgs; [
    quickshell
    foot # terminal
    waybar # bar
    mako # notifications
    libnotify # notify-send
    swayosd # volume/brightness popups
    walker # launcher and menus
    elephant # walker's backend
    awww # wallpaper
    hyprshot # screenshots
    hyprsunset # night light
    hypridle # idle / screen off
    wl-clipboard
    cliphist # clipboard history
    playerctl # media keys
    wiremix # audio TUI
    bluetui # Bluetooth TUI
    # Wi-Fi TUI: nmtui, part of NetworkManager
    # lock screen: hyprlock, from modules/desktop/default.nix
  ];
}
