# Home Manager on its own, without NixOS: what the Mac
# (home/darwin.nix), other Linux distros (home/generic-linux.nix) and the
# carry-in shell (home/carry.nix) share. flake.nix, mkHome, adds it. On
# NixOS the system does these things itself (modules/desktop/theme.nix,
# modules/system/home-manager.nix).
{ config, lib, pkgs, inputs, ... }:

let
  themes = import ../themes/load.nix { inherit lib pkgs; };
in
{
  # Stylix's Home Manager module: on NixOS the system's Stylix adds it; here
  # we add it ourselves, with the same theme settings (themes/load.nix),
  # minus the mouse cursor (no desktop of ours to show it; macOS draws its
  # own). removeAttrs: the set without those names.
  imports = [ inputs.stylix.homeModules.stylix ];
  # Only the programs this config sets up get the theme (autoEnable = false,
  # then a list). Left to itself, Stylix also themes programs it finds on
  # the system, whether or not we use them: GTK, GNOME's text editor and
  # image viewer (through GNOME's settings), gedit, X resources, fonts. On a
  # shared Ubuntu server that would change my GNOME session; on the Mac it
  # wrote files for apps that aren't there.
  # `stylix = <a set>` and `stylix.targets = ...` can't both be written in
  # one module, so `//` adds them to the set.
  stylix = removeAttrs (themes.stylix config.my.themeSettings) [ "cursor" ] // {
    autoEnable = false;
    targets = lib.genAttrs [
      "bat" "btop" "fzf" "lazygit" "starship" "tmux" "yazi" # home/shell.nix, dev.nix
      "ghostty" # the Mac's terminal (home/darwin.nix)
      "font-packages" # the theme's fonts, for the terminal
    ] (_: { enable = true; });
  };

  # Whose home this is: the machine's settings.nix sets my.user.name.
  home.username = config.my.user.name;

  # The `home-manager` command, which `rebuild` uses (home-manager switch),
  # and `home-manager generations` to see or go back to an older one.
  programs.home-manager.enable = true;
  # No "N unread news items" after every switch (`home-manager news`
  # still shows them).
  news.display = "silent";

  # ~/.nixos-local: this machine's own Home Manager files, as on NixOS
  # (home/folders.nix). Here they're in my home, not /etc/nixos:
  # ~/.config/nixconfig-machine (flake.nix, mkHome).
  home.file.".nixos-local".source = config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/.config/nixconfig-machine/local";
}
