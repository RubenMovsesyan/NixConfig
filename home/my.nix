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

    # Macs only (null elsewhere): bootstrap.sh asks there. Read by the
    # ios-cpp-app skill, from the this-machine skill's options list.
    apple.bundlePrefix = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)*");
      default = null;
      example = "com.example";
      description = "Start of the bundle ids of my iOS apps (reverse domain); an app adds its name.";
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

    # Programs installed outside Nix (by their own installer, e.g. Devin's
    # in ~/.local/bin), each by its full path: only these, not the rest of
    # their folder. Linked into my profile (home/scripts.nix): the link
    # holds only the path, so an update of the program (a new version,
    # overwritten in place) needs no rebuild. A program Nix also has comes
    # from Nix. Per machine: ~/.nixos-local/home/programs.nix (bootstrap
    # writes it on the Mac and other distros).
    programs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "~/.local/bin/devin" "/opt/tools/bin/sometool" ];
      description = "Programs from outside Nix to put on PATH, by full path (~/ allowed).";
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
