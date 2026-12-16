# Packages that come from a project's own flake instead of nixpkgs, for
# fast-moving software where nixpkgs lags behind.
#
# Adding one takes three steps:
#   1. flake.nix: add the input (with `inputs.nixpkgs.follows = "nixpkgs"`)
#   2. here: add its package to the list below
#   3. here: add its binary cache, if it has one, so we download instead of
#      compiling
{ inputs, pkgs, ... }:

let
  # The machine's platform, e.g. "x86_64-linux". Flakes publish packages
  # per platform: inputs.<name>.packages.<system>.<package>.
  system = pkgs.stdenv.hostPlatform.system;
in
{
  environment.systemPackages = [
    # inputs.someapp.packages.${system}.default
  ];

  # Binary caches of those projects. `extra-` adds to the official
  # cache.nixos.org instead of replacing it.
  nix.settings.extra-substituters = [
    # "https://someapp.cachix.org"
  ];
  nix.settings.extra-trusted-public-keys = [
    # "someapp.cachix.org-1:..."
  ];
}
