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

  # Lock screen (hyprlock needs a PAM entry to check the password). This
  # also turns on hypridle as a systemd user service, which we use only to
  # lock before sleep (home/config/hypr/hypridle.conf).
  programs.hyprlock.enable = true;
  # hyprlock reads the fingerprint reader itself, at the same time as the
  # password field. Its PAM entry must check the password only: with
  # fprintd on, NixOS adds the fingerprint to every PAM entry by default,
  # and then typing a password would wait for the reader first.
  security.pam.services.hyprlock.fprintAuth = false;

  # Polkit agent: the password dialog when an app asks for admin rights
  # (enrolling a fingerprint, mounting a disk, ...). Soteria, a small GTK
  # one, run as a systemd user service. hyprpolkitagent 0.2.0 crashed
  # whenever it opened its dialog (in its toolkit, hyprtoolkit).
  security.soteria.enable = true;
  # Stop it with the desktop session (partOf). Otherwise, at logout it
  # loses Hyprland, crashes, is restarted in the ended session five times in
  # a row, and systemd gives up: no password prompts after logging back in.
  systemd.user.services.polkit-soteria.partOf = [ "graphical-session.target" ];

  # Tell Electron/Chromium apps (Discord, ...) to use Wayland directly.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";
}
