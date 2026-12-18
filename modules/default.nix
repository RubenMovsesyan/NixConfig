# Every module, on every machine. Optional groups are imported too, but stay
# switched off until a machine turns them on (`my.<group>.enable`).
{ ... }:

{
  imports = [
    ./system/nix.nix
    ./system/locale.nix
    ./system/users.nix
    ./system/home-manager.nix
    ./system/hardware.nix
    ./system/kernel.nix
    ./system/nvidia.nix
    ./system/laptop.nix
    ./system/peripherals.nix
    ./system/networking.nix
    ./system/security.nix
    ./system/agents.nix # my.* options written out for the agent skills

    ./desktop

    ./packages/unstable.nix
    ./packages/flake-packages.nix

    ./optional/gaming.nix
    ./optional/creative.nix
    ./optional/virtualisation.nix

    ./vm.nix
  ];
}
