# My scripts: the files in home/bin are linked live into ~/.local/bin, plus
# the `dotfiles` command, which is packaged (it must work even while I'm
# editing files with it).
{ config, lib, pkgs, live, ... }:

let
  # builtins.readDir gives { "name" = "regular"; ... } for a folder. Most
  # of them drive our desktop (Wayland, Quickshell); a machine without it
  # (the Mac, a terminal-only Ubuntu: my.desktop.enable) gets only the
  # ones that work there.
  scripts =
    if config.my.desktop.enable then builtins.attrNames (builtins.readDir ./bin)
    else [ "rebuild" "nixos-local" ];

  dotfiles = pkgs.writeShellApplication {
    name = "dotfiles";
    runtimeInputs = with pkgs; [ coreutils git ];
    text = builtins.readFile ./dotfiles.sh;
  };
in
{
  # lib.genAttrs turns a list of names into an attribute set:
  #   [ "a" "b" ]  ->  { "a" = f "a"; "b" = f "b"; }
  home.file = lib.genAttrs (map (name: ".local/bin/${name}") scripts)
    (target: { source = live "bin/${baseNameOf target}"; });

  # It finds the repo through $NIXCONFIG (home/default.nix).
  home.packages = [ dotfiles ];
}
