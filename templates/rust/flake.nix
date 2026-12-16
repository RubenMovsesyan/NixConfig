# Development environment for a Rust project.
# Entering the folder loads it (direnv, .envrc). The Rust toolchain is
# nixpkgs' stable Rust; for nightly or an exact version, use rust-overlay.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in
    {
      devShells.x86_64-linux.default = pkgs.mkShell {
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
    };
}
