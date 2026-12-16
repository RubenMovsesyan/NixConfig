# Network, firewall, VPN and SSH.
{ config, lib, ... }:

{
  options.my.ssh.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Run an SSH server (key login only).";
  };

  config = {
    networking.networkmanager.enable = true;
    # Internet check: every few minutes NetworkManager fetches this page and
    # compares the answer. That's how it knows "connected but no internet" or
    # "captive portal" (hotel/cafe login page), which the bar's network
    # widget shows. (The address is GNOME's public check page.)
    networking.networkmanager.settings.connectivity = {
      uri = "http://nmcheck.gnome.org/check_network_status.txt";
      response = "NetworkManager is online";
      interval = 300; # seconds
    };
    # NetworkManager does DHCP itself. Installer hardware files (and NixOS's
    # default) also turn on the separate dhcpcd client, which would fight
    # NetworkManager over the same interfaces; a plain value beats their
    # lib.mkDefault.
    networking.useDHCP = false;
    networking.firewall.enable = true;

    # Tailscale. First time on each machine: `sudo tailscale up`.
    services.tailscale.enable = true;
    # Let my user run `tailscale up` / `tailscale down` without sudo (the bar's
    # network widget has a Tailscale switch). Applied with `tailscale set`.
    services.tailscale.extraSetFlags = [ "--operator=rmovs" ];

    # SSH server: keys only, no passwords, no root login. The firewall port
    # opens automatically.
    services.openssh = lib.mkIf config.my.ssh.enable {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
      };
    };

    # Public keys allowed to log in as me (public keys are safe to publish).
    users.users.rmovs.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILP59f3lME9sbPue3lan0fAFldkptJAdeBTgpu/PtiBI rmovs@rmdesk"
    ];
  };
}
