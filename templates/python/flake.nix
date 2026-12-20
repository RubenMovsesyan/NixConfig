# Development environment for a Python project.
# Entering the folder loads it (direnv, .envrc). Python itself comes from Nix;
# uv manages the project's packages in .venv (`uv init`, `uv add <pkg>`).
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
      devShells = forAll (pkgs:
        let python = pkgs.python313; in {
          default = pkgs.mkShell {
            packages = [
              python
              pkgs.uv
              pkgs.ruff # linter + formatter
              pkgs.basedpyright # language server / type checker
            ];

            env = {
              # Make uv use Nix's Python instead of downloading its own.
              UV_PYTHON = "${python}/bin/python";
              UV_PYTHON_DOWNLOADS = "never";
            };
          };
        });
    };
}
