# Development tools that are the same in every directory. Compilers and
# language tools are NOT here: each project brings its own (templates/).
{ pkgs, live, ... }:

{
  # Project environments: entering a directory with an .envrc (`use flake`)
  # loads that project's devShell; leaving it unloads it. nix-direnv caches
  # the environment, so entering is instant after the first time.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Neovim with LazyVim. LazyVim installs its own plugins and Mason its
  # language servers (they run thanks to nix-ld). extraPackages are on
  # Neovim's PATH ONLY, not globally: what LazyVim needs to build
  # treesitter parsers and install servers.
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    extraPackages = with pkgs; [
      gcc
      gnumake
      tree-sitter
      nodejs
      unzip
      curl
      ripgrep
      fd
    ];
  };
  xdg.configFile."nvim".source = live "config/nvim";

  programs.gh.enable = true;
  programs.lazygit.enable = true;

  # claude, codex and herdr come from their own flakes:
  # modules/packages/flake-packages.nix
}
