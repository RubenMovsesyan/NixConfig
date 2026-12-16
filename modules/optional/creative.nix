# Creative apps. Everything is off: turn the group on for a machine, then
# pick apps, e.g. in flake.nix:
#   mkHost "rmdesk" [ { my.creative = { enable = true; blender = true; }; } ]
{ config, lib, pkgs, ... }:

let
  cfg = config.my.creative;

  part = description: lib.mkOption {
    type = lib.types.bool;
    default = false;
    inherit description;
  };

  # Each app: option name -> package. Blender gets CUDA on NVIDIA machines
  # (downloaded from the CUDA cache set up in modules/system/nvidia.nix).
  apps = {
    blender =
      if config.my.nvidia.enable
      then pkgs.blender.override { cudaSupport = true; }
      else pkgs.blender;
    gimp = pkgs.gimp;
    krita = pkgs.krita;
    kdenlive = pkgs.kdePackages.kdenlive;
    davinci-resolve = pkgs.davinci-resolve;
    audacity = pkgs.audacity;
    obs = pkgs.obs-studio;
  };
in
{
  # lib.mapAttrs makes one option per app from the list above.
  options.my.creative = {
    enable = part "Creative group (master switch).";
  } // lib.mapAttrs (name: _: part "Install ${name}.") apps;

  config = lib.mkIf cfg.enable {
    # Keep the apps whose switch is on (lib.filterAttrs), take their packages
    # (builtins.attrValues).
    environment.systemPackages = builtins.attrValues
      (lib.filterAttrs (name: _: cfg.${name}) apps);
  };
}
