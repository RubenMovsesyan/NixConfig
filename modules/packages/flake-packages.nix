# Packages that come from a project's own flake instead of nixpkgs, for
# software that isn't in nixpkgs or where nixpkgs lags behind.
#
# Adding one takes three steps:
#   1. flake.nix: add the input (follow our nixpkgs unless it has a cache)
#   2. here: add its package to the list below
#   3. here: add its binary cache, if it has one, so we download instead of
#      compiling
#
# Update one with `nix flake update <input>`, all with `nix flake update`.
{ inputs, pkgs, ... }:

let
  # The machine's platform, e.g. "x86_64-linux". Flakes publish packages
  # per platform: inputs.<name>.packages.<system>.<package>.
  system = pkgs.stdenv.hostPlatform.system;
in
{
  environment.systemPackages = [
    # Zen is installed by its Home Manager module instead (home/zen.nix).
    inputs.claude-code.packages.${system}.claude-code
    inputs.llm-agents.packages.${system}.codex
    inputs.herdr.packages.${system}.herdr
  ];

  # Binary caches of those projects. `extra-` adds to the official
  # cache.nixos.org instead of replacing it.
  nix.settings.extra-substituters = [
    "https://claude-code.cachix.org" # claude-code
    "https://cache.numtide.com" # llm-agents (codex)
  ];
  nix.settings.extra-trusted-public-keys = [
    "claude-code.cachix.org-1:YeXf2aNu7UTX8Vwrze0za1WEDS+4DuI2kVeWEE4fsRk="
    "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
  ];
}
