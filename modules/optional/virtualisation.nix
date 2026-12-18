# Virtual machines and containers. Off: turn the group on for a machine, and
# every part comes with it unless switched off, e.g. in flake.nix:
#   mkHost "rmdesk" [ { my.virtualisation = { enable = true; waydroid = false; }; } ]
{ config, lib, ... }:

let
  cfg = config.my.virtualisation;

  part = description: lib.mkOption {
    type = lib.types.bool;
    default = true;
    inherit description;
  };
in
{
  options.my.virtualisation = {
    enable = lib.mkEnableOption "the virtualisation group"; # default false
    qemu = part "QEMU/KVM virtual machines with virt-manager.";
    podman = part "Podman containers (also answers to `docker`).";
    waydroid = part "Waydroid: Android apps.";
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (lib.mkIf cfg.qemu {
      virtualisation.libvirtd.enable = true;
      programs.virt-manager.enable = true;
      users.users.${config.my.user.name}.extraGroups = [ "libvirtd" ];
    })

    (lib.mkIf cfg.podman {
      virtualisation.podman = {
        enable = true;
        dockerCompat = true; # `docker` command runs podman
        defaultNetwork.settings.dns_enabled = true; # containers find each other by name
      };
    })

    (lib.mkIf cfg.waydroid { virtualisation.waydroid.enable = true; })
  ]);
}
