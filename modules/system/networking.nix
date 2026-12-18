# Network, firewall, VPN and SSH.
{ config, lib, ... }:

{
  options.my.ssh.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Run an SSH server (the user's password or a key; no root login).";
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
    # Let the main user run `tailscale up` / `tailscale down` without sudo
    # (the bar's network widget has a Tailscale switch). Applied with
    # `tailscale set`.
    services.tailscale.extraSetFlags = [ "--operator=${config.my.user.name}" ];

    # SSH server: the user's password or a key, no root login. Passwords so
    # a new machine can be reached right away; keys, when wanted, go in that
    # machine's ~/.ssh/authorized_keys (no rebuild: sshd reads the file
    # itself). No keys are in this repo. The firewall port opens
    # automatically.
    services.openssh = lib.mkIf config.my.ssh.enable {
      enable = true;
      settings = {
        PasswordAuthentication = true;
        KbdInteractiveAuthentication = false; # the password prompt is enough
        PermitRootLogin = "no";
      };
    };
  };
}
