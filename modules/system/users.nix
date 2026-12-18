# My user account and login shell.
{ lib, pkgs, ... }:

{
  # The email my git commits carry (home/git.nix). A machine setting, not
  # in the repo: bootstrap.sh asks for it and writes it to the machine's
  # /etc/nixos/settings.nix. null = none set (git asks when committing).
  options.my.git.email = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Email for git commits on this machine.";
  };

  # With `options` in a module, its settings go under `config`.
  config = {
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
  };
}
