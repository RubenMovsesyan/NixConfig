# Development environment for a Rust project.
# Entering the folder loads it (direnv, .envrc). The Rust toolchain is
# nixpkgs' stable Rust; for nightly or an exact version, use rust-overlay.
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
      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            rustc
            cargo
            clippy
            rustfmt
            rust-analyzer
          ];

          # rust-analyzer needs the standard library's source.
          env.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
        };
      });
    };
}
