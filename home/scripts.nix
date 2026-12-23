# What's on PATH besides Nix's packages:
#   - my scripts: the files in home/bin, live (links to the repo's files),
#     plus the `dotfiles` command, which is packaged (it must work even
#     while I'm editing files with it)
#   - this machine's programs from outside Nix (my.programs, home/my.nix)
# Both go in my profile (home.packages): on PATH everywhere Nix's programs
# are (shells, the desktop, services, `ssh host command`), with no folder
# of my own on PATH (~/.local/bin isn't: installers drop anything there).
{ config, lib, pkgs, ... }:

let
  # builtins.readDir gives { "name" = "regular"; ... } for a folder. Most
  # of them drive our desktop (Wayland, Quickshell); a machine without it
  # (the Mac, a terminal-only Ubuntu: my.desktop.enable) gets only the
  # ones that work there.
  scripts =
    if config.my.desktop.enable then builtins.attrNames (builtins.readDir ./bin)
    else [ "rebuild" "nixos-local" "nixconfig-status" "nixconfig-update" ];

  # linkFarm <name> <bin/name -> path>: a package whose bin/ is links to
  # the paths given. A path outside /nix/store is only text to Nix: it
  # isn't copied, checked or even required to exist when this is built; it
  # is followed when the program runs. That's what keeps both of these live:
  # an edited script, an updated program.
  linkBin = name: paths: pkgs.linkFarm name
    (lib.mapAttrs' (n: path: lib.nameValuePair "bin/${n}" path) paths);

  myScripts = linkBin "my-scripts" (lib.genAttrs scripts
    (name: "${config.my.dotfiles.repo}/home/bin/${name}"));

  # "~/x" -> "/home/me/x" (Nix doesn't know ~; the home folder differs:
  # /home/<user>, /Users/<user> on a Mac).
  expand = path:
    if lib.hasPrefix "~/" path
    then "${config.home.homeDirectory}/${lib.removePrefix "~/" path}"
    else path;
  programs = map expand config.my.programs;

  # lib.lowPrio: when a program has the same name as one of Nix's packages,
  # Nix's wins (instead of an error about two packages with the same file).
  myPrograms = lib.lowPrio (linkBin "my-programs"
    (lib.listToAttrs (map (path: lib.nameValuePair (baseNameOf path) path) programs)));

  dotfiles = pkgs.writeShellApplication {
    name = "dotfiles";
    runtimeInputs = with pkgs; [ coreutils git ];
    text = builtins.readFile ./dotfiles.sh;
  };
in
{
  # Checked when the configuration is built: a wrong entry stops the build
  # with this message rather than silently giving a broken link.
  assertions = map (path: {
    assertion = lib.hasPrefix "/" path;
    message = "my.programs: \"${path}\" isn't a full path (start it with / or ~/).";
  }) programs ++ [{
    assertion = lib.allUnique (map baseNameOf programs);
    message = "my.programs: two programs with the same name.";
  }];

  home.packages = [ myScripts dotfiles ]
    ++ lib.optional (programs != [ ]) myPrograms;
}
