# Nix itself: flakes, cleanup, and running downloaded programs.
{ ... }:

{
  # Flakes and the new `nix` command are still labelled "experimental".
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Users allowed to copy builds into this machine's /nix/store (deploy.sh
  # builds on the desktop and copies the result over). wheel = the admin
  # group, who can run anything with sudo anyway.
  nix.settings.trusted-users = [ "root" "@wheel" ];

  # Weekly cleanup: delete generations older than 30 days, then everything in
  # /nix/store that no remaining generation uses.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # Store identical files only once (hard links), on a schedule.
  nix.optimise.automatic = true;

  # Allow closed-source packages: NVIDIA, CUDA, Discord, Spotify, Steam, ...
  nixpkgs.config.allowUnfree = true;

  # NixOS has no /lib or /usr/lib, so ordinary downloaded Linux binaries
  # can't find their libraries. nix-ld provides a loader that makes them run
  # (e.g. language servers that LazyVim/Mason download).
  programs.nix-ld.enable = true;

  # No automatic upgrades: updates happen on purpose, with `nix flake update`.

  # The NixOS release these machines were FIRST installed with. It is NOT the
  # version you run: never bump it when upgrading. It keeps old state
  # (databases and the like) compatible. A machine installed later can keep
  # this value too.
  system.stateVersion = "26.11";
}
