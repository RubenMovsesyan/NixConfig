# My scripts: every file in home/bin is linked live into ~/.local/bin, plus
# the `dotfiles` command, which is packaged (it must work even while I'm
# editing files with it).
{ config, lib, pkgs, live, ... }:

let
  # builtins.readDir gives { "name" = "regular"; ... } for a folder.
  scripts = builtins.attrNames (builtins.readDir ./bin);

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

  home.packages = [ dotfiles ];
  home.sessionVariables.DOTFILES_REPO = config.my.dotfiles.repo;
}
