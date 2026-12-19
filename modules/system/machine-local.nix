# The machine's own settings that aren't in this (public) repo and aren't
# bootstrap's answers: /etc/nixos/local/ (NOTES.md, "Machine-local
# settings"; the machine-local skill).
#
#   /etc/nixos/local/*.nix        NixOS modules: drives, services, packages,
#                                 hardware quirks only this machine has
#   /etc/nixos/local/home/*.nix   Home Manager modules for the main user
#
# flake.nix (mkHost) reads every .nix file there at each build. The folder
# belongs to the main user (edit and commit without sudo; only the rebuild
# needs it) and is its own git repo: home/bin/nixos-local creates it and
# commits what changed before every rebuild or deploy. ~/.nixos-local
# links to it (home/folders.nix).
#
# Secrets (passwords, keys) never go in there: each build copies
# /etc/nixos into the Nix store, which every user can read. They go in
# /var/lib/secrets (root only), and a setting points at the file.
{ config, lib, ... }:

let
  user = config.my.user.name;
  group = config.users.users.${user}.group;
in
{
  options.my.machineLocal.files = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    internal = true;
    description = "The machine's own files in /etc/nixos/local (set by flake.nix), for the this-machine skill.";
  };

  # A module that declares options (above) puts its settings under
  # `config`; one without options may write them at the top level.
  #
  # systemd-tmpfiles makes sure these exist with this owner and mode, at
  # boot and at every switch; it never touches the files inside.
  #   d <path> <mode> <owner> <group> -
  config.systemd.tmpfiles.rules = [
    "d /etc/nixos/local 0755 ${user} ${group} -"
    "d /etc/nixos/local/home 0755 ${user} ${group} -"
    "d /var/lib/secrets 0700 root root -"
  ];
}
