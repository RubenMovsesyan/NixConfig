# Development environment for this iOS app. Entering the folder loads it
# (direnv, .envrc); `nix flake update` moves it to newer tool versions.
#
# The compiler is NOT from Nix: iOS builds need Apple's clang, the iPhone
# SDKs, metal and the simulator, which only come with Xcode. Hence
# mkShellNoCC ("no C compiler"): plain mkShell would put Nix's clang and
# macOS SDK in front, and xcrun would no longer find Xcode's.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.aarch64-darwin; # iOS apps build only on a Mac
    in
    {
      devShells.aarch64-darwin.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          clang-tools # clangd, clang-format, clang-tidy
          python3 # used by ios/run.sh and ios/install-device.sh
          # python3Packages.huggingface-hub # hf: tools/download_model.sh
        ];
      };
    };
}
