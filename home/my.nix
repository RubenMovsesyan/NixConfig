# The machine's answers that my user's settings need: who I am, the git
# email, the theme. Home Manager options, so the same home modules work on
# both kinds of machine:
#   NixOS  the system has the same my.* options (bootstrap.sh's answers in
#          /etc/nixos/settings.nix); modules/system/home-manager.nix
#          copies their values in here.
#   Mac    Home Manager only, no system config: the Mac's own settings.nix
#          sets them directly (flake.nix, mkMac).
{ config, lib, pkgs, ... }:

let
  themes = import ../themes/load.nix { inherit lib pkgs; };
in
{
  options.my = {
    user = {
      name = lib.mkOption {
        type = lib.types.str;
        default = "user";
        description = "The main user's login name.";
      };
      fullName = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "The main user's full name: git's user.name.";
      };
    };

    git.email = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Email for git commits on this machine.";
    };

    # Terminal only, or our desktop too? On NixOS always on (the system
    # passes true in: modules/system/home-manager.nix); on another distro a
    # bootstrap question (NOTES.md, "Other Linux distros"); off there, my
    # home has nothing a desktop session sees.
    desktop.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Set up our desktop (Hyprland, the bar, apps), not just the terminal environment.";
    };

    # Folders of programs installed outside Nix (by their own installer,
    # e.g. ~/.devin/bin), added to PATH after Nix's. Installers usually add
    # them to ~/.bashrc or ~/.profile, which Home Manager writes on another
    # distro: bootstrap.sh finds such lines and offers to keep them here.
    extraPath = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "$HOME/.devin/bin" ];
      description = "Extra folders for PATH (this machine's programs from outside Nix).";
    };

    theme = lib.mkOption {
      type = lib.types.enum themes.names;
      default = "dune";
      description = "The theme: a folder in themes/.";
    };
    # The loaded theme (themes/load.nix), for modules that need more than
    # Stylix's colours. readOnly: set here only; internal: left out of
    # documentation.
    themeSettings = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      internal = true;
    };

    # The machine's own Home Manager files (local/home/*.nix), for the
    # this-machine skill. Set by flake.nix.
    machineLocal.files = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      internal = true;
      description = "The machine's own files in local/ (set by flake.nix).";
    };
  };

  config.my.themeSettings = themes.load config.my.theme;
}
