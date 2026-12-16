# Shared by every machine: user, base packages, Nix settings, locale.
# Nothing hardware-specific goes here.
{ config, pkgs, lib, ... }:

{
  time.timeZone = "America/Los_Angeles"; # change to yours
  i18n.defaultLocale = "en_US.UTF-8";

  users.users.rmovs = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ]; # wheel = may use sudo
  };

  # `with pkgs;` brings everything in pkgs into scope for the expression
  # after it, so we can write `git` instead of `pkgs.git`.
  environment.systemPackages = with pkgs; [
    git
    vim
    htop
  ];

  networking.networkmanager.enable = true;

  # Flakes and the new `nix` command are still labelled "experimental".
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # The NixOS release these machines were FIRST installed with. It is NOT the
  # version you run: never bump it when upgrading. It keeps old state
  # (databases and the like) compatible. A machine installed later can keep
  # this value too.
  system.stateVersion = "26.11";
}
