# Everyday graphical apps. (Zen browser comes from its own flake:
# modules/packages/flake-packages.nix.)
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    discord # official client; alternatives (Vesktop, native client): later
    spotify
    localsend # share files with phones/other machines (has a window rule)
  ];

  # LocalSend needs its port open to receive files.
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];
}
