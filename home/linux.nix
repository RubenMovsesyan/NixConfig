# The Linux desktop part of my user's setup, on top of home/default.nix
# (what every machine shares). Loaded on NixOS only
# (modules/system/home-manager.nix).
#
# Why a second list instead of `lib.optionals pkgs.stdenv.isLinux [ ... ]`
# in default.nix: `imports` is read before `pkgs` exists (pkgs is itself
# part of the configuration being built), so it can't depend on it.
{ ... }:

{
  imports = [
    ./theming # the theme for what Stylix doesn't cover
    ./desktop.nix # Hyprland, Quickshell, foot, ...
    ./apps.nix
    ./folders.nix # Documents, Downloads, ..., Scratch, Games
    ./zen.nix # Zen browser and its settings (keyboard shortcuts)
    ./compose.nix # Caps Lock compose: ~/.XCompose (name, email, accents)
  ];
}
