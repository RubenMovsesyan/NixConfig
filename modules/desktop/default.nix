# The desktop: Hyprland + Quickshell, started from the console login on tty1
# (see home/shell.nix). The desktop's own config files are in home/desktop.nix.
{ pkgs, ... }:

{
  imports = [
    ./audio.nix
    ./fonts.nix
    ./apps.nix
  ];

  # Hyprland, plus what it needs from the system: its portal (screen sharing,
  # file pickers), polkit, session files.
  programs.hyprland.enable = true;

  # GTK file picker etc. for apps that ask the portal for one.
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  # Lock screen (hyprlock needs a PAM entry to check the password).
  programs.hyprlock.enable = true;

  # Tell Electron/Chromium apps (Discord, ...) to use Wayland directly.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";
}
