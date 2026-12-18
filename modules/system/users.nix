# The main user's account and login shell.
#
# Which user is a machine setting, not part of this config: whoever the
# machine was installed with (bootstrap.sh writes `my.user.name` into the
# machine's /etc/nixos/settings.nix). Everything else that needs the name
# reads `config.my.user.name`: groups, Home Manager, Tailscale.
{ config, lib, pkgs, ... }:

{
  options.my.user = {
    name = lib.mkOption {
      type = lib.types.str;
      # The VM's (modules/vm.nix gives it a test password). Every real
      # machine sets its own.
      default = "user";
      description = "The main user's login name: gets the desktop, dotfiles and agent skills.";
    };
    fullName = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "The main user's full name: the account's description and git's user.name.";
    };
  };

  # The email git commits carry (home/git.nix). A machine setting, not in
  # the repo: bootstrap.sh asks for it and writes it to the machine's
  # /etc/nixos/settings.nix. null = none set (git asks when committing).
  options.my.git.email = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Email for git commits on this machine.";
  };

  # With `options` in a module, its settings go under `config`.
  config = {
    # `users.users.${name}`: an attribute name computed from a value. If the
    # account exists already (made by the installer), NixOS keeps its
    # password and uid and only adds what's set here (users.mutableUsers,
    # NixOS's default, lets `passwd` manage the password).
    users.users.${config.my.user.name} = {
      isNormalUser = true;
      # lib.mkIf: only with a name; else the account keeps its own.
      description = lib.mkIf (config.my.user.fullName != null) config.my.user.fullName;
      extraGroups = [
        "wheel" # may use sudo
        "networkmanager"
        "video" # brightness
        "input"
      ];
      shell = pkgs.zsh;
      # The password is the account's own (set in the installer, or with
      # `passwd`); none is in the config. VMs get a test password, see
      # modules/vm.nix.
    };

    # zsh as login shell must also be enabled system-wide (it registers it in
    # /etc/shells and sets up completion). bash stays installed as a fallback:
    # NixOS always includes it.
    programs.zsh.enable = true;
  };
}
