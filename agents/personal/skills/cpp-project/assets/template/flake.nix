# Development environment for this C++ project (C++23, clang, buildcpp).
# Entering the folder loads it (direnv, .envrc); `nix flake update` moves it
# to newer tool versions. Add whatever else this project needs to `packages`.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      # The same shell on Linux and the Mac: forAll makes
      # { x86_64-linux = f <Linux pkgs>; aarch64-darwin = f <Mac pkgs>; }.
      forAll = f: nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ]
        (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # mkShell with clang's stdenv: CC/CXX point at clang/clang++, and
      # clang++ is on PATH.
      devShells = forAll (pkgs: {
        default = (pkgs.mkShell.override { stdenv = pkgs.clangStdenv; }) {
          packages = with pkgs; [
            clang-tools # clangd, clang-format, clang-tidy
            lldb
            # cmake ninja   # only if a dependency builds with CMake; the
                            # project itself builds with buildcpp (build.cpp)
          ]
          # gdb doesn't run on macOS (lldb does both).
          ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ gdb ];

          # Project-specific environment variables:
          # env.SOME_VAR = "value";
        };
      });
    };
}
