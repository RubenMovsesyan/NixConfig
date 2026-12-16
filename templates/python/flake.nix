# Development environment for a Python project.
# Entering the folder loads it (direnv, .envrc). Python itself comes from Nix;
# uv manages the project's packages in .venv (`uv init`, `uv add <pkg>`).
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      python = pkgs.python313;
    in
    {
      devShells.x86_64-linux.default = pkgs.mkShell {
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
    };
}
