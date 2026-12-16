# Development environment for a C++ project (C++23, clang).
# Entering the folder loads it (direnv, .envrc); `nix flake update` moves it
# to newer tool versions. Add whatever else this project needs to `packages`.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in
    {
      # mkShell with clang's stdenv: CC/CXX point at clang/clang++, and
      # clang++ is on PATH.
      devShells.x86_64-linux.default = (pkgs.mkShell.override { stdenv = pkgs.clangStdenv; }) {
        packages = with pkgs; [
          clang-tools # clangd, clang-format, clang-tidy
          lldb
          gdb
          # cmake ninja   # only if a dependency builds with CMake
        ];

        # Project-specific environment variables:
        # env.SOME_VAR = "value";
      };
    };
}
