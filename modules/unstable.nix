# Packages taken from nixos-unstable instead of the stable base.
#
# Everything else comes from stable. List a package here only when you need
# a newer version than stable has.
{ inputs, pkgs, ... }:

{
  # An "overlay" adds to or changes the package set. This one adds
  # `pkgs.unstable`, the whole unstable package set, so any module can write
  # `pkgs.unstable.<name>`.
  #   final = the package set after all overlays
  #   prev  = the package set before this overlay
  # Nix is lazy: unstable is only evaluated when something actually uses it.
  nixpkgs.overlays = [
    (final: prev: {
      unstable = import inputs.nixpkgs-unstable {
        # `inherit (x) y;` is short for `y = x.y;`
        inherit (prev.stdenv.hostPlatform) system;
        config = prev.config; # same settings as stable (e.g. allowUnfree)
      };
    })
  ];

  # The packages to take from unstable. Empty for now.
  environment.systemPackages = with pkgs.unstable; [
  ];
}
