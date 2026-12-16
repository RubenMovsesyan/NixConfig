# flake.nix: the entry point of the repo.
#
# The whole file is ONE Nix expression: an attribute set (the { ... }),
# Nix's version of a JSON object / dictionary.
{
  # A string. Shown by `nix flake show`.
  description = "Ruben's NixOS configurations";

  # inputs: the external things this repo depends on. The exact commit of
  # each gets recorded in flake.lock, so every build uses the same versions
  # until you run `nix flake update` on purpose.
  inputs = {
    # The stable base: everything comes from here unless said otherwise.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Rolling release, for the few packages listed in modules/unstable.nix.
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Projects that ship their own flake go here; their packages are used in
    # modules/flake-packages.nix. Make each one reuse our nixpkgs, e.g.:
    #   someapp.url = "github:someone/someapp";
    #   someapp.inputs.nixpkgs.follows = "nixpkgs";
  };

  # outputs is a FUNCTION. `{ self, nixpkgs, ... }:` means: "take one
  # argument, an attribute set, and pull the attributes `self` and `nixpkgs`
  # out of it; `...` means ignore any others". `inputs@` additionally names
  # the WHOLE argument `inputs`. Everything after the colon is the
  # function's body, i.e. what it returns.
  outputs = inputs@{ self, nixpkgs, ... }:
    # let ... in: define local names, usable in the expression after `in`.
    let
      # mkHost is a function of TWO arguments, written as a function that
      # returns a function: `hostName: extraModules: ...`.
      # Call it like `mkHost "rmlaptop" [ ]`.
      #
      # Every machine gets the same modules; only the hostname differs.
      # extraModules is the escape hatch for hardware that cannot be
      # generic (e.g. an NVIDIA GPU). Leave it empty when you can.
      mkHost = hostName: extraModules: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        # Extra arguments handed to every module, next to pkgs, config, lib.
        # `inherit inputs;` is short for `inputs = inputs;`.
        specialArgs = { inherit inputs; };
        # modules: a list (square brackets, items separated by spaces, NOT
        # commas). Paths like ./modules/common.nix are their own type in
        # Nix, not strings: they are relative to this file.
        modules = [
          ./modules/common.nix
          ./modules/hardware.nix
          ./modules/unstable.nix
          ./modules/flake-packages.nix
          ./modules/vm.nix
          # A module can also be written inline, as a plain attribute set.
          { networking.hostName = hostName; }
        ] ++ extraModules; # ++ joins two lists
      };
    in
    {
      # One entry per machine. Each can also be built as a test VM.
      nixosConfigurations = {
        rmlaptop = mkHost "rmlaptop" [ ];
      };
    };
}
