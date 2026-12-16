# My user account and login shell.
{ pkgs, ... }:

{
  users.users.rmovs = {
    isNormalUser = true;
    description = "Ruben Movsesyan";
    extraGroups = [
      "wheel" # may use sudo
      "networkmanager"
      "video" # brightness
      "input"
    ];
    shell = pkgs.zsh;
    # The real password is set on the machine with `passwd` (later: from an
    # encrypted secret). VMs get a test password, see modules/vm.nix.
  };

  # zsh as login shell must also be enabled system-wide (it registers it in
  # /etc/shells and sets up completion). bash stays installed as a fallback:
  # NixOS always includes it.
  programs.zsh.enable = true;
}
