# Development tools that are the same in every directory. Compilers and
# language tools are NOT here: each project brings its own (templates/).
{ lib, pkgs, live, ... }:

{
  # Project environments: entering a directory with an .envrc (`use flake`)
  # loads that project's devShell; leaving it unloads it. nix-direnv caches
  # the environment, so entering is instant after the first time.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    # No "direnv: loading ... export +AR +AS ..." lines: our own one-line
    # message replaces them (home/config/zsh/direnv). Errors still show.
    silent = true;
    config.global.hide_env_diff = true;
  };
  # lib.mkAfter: put this at the END of .zshrc, after direnv's hook, so our
  # message sees the environment direnv just loaded.
  programs.zsh.initContent = lib.mkAfter "source ~/.config/zsh/direnv";

  # Neovim with LazyVim. LazyVim installs its own plugins and Mason its
  # language servers (they run thanks to nix-ld). Home Manager's
  # programs.neovim would write its own nvim/init.lua over LazyVim's, so we
  # wrap Neovim ourselves: the tools LazyVim needs to build treesitter
  # parsers and install servers go on Neovim's PATH ONLY, not globally.
  # (EDITOR=nvim is set in home/config/zsh/envs.)
  home.packages = [
    (pkgs.symlinkJoin {
      name = "neovim";
      paths = [ pkgs.neovim ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      # lib.makeBinPath: list of packages -> "/nix/store/...-gcc/bin:...".
      postBuild = ''
        wrapProgram $out/bin/nvim --suffix PATH : ${lib.makeBinPath (with pkgs; [
          gcc
          gnumake
          tree-sitter
          nodejs
          unzip
          curl
          ripgrep
          fd
          kdePackages.qtdeclarative # qmlls: QML language server (Quickshell)
        ])}
      '';
    })

    # hunk: a terminal diff viewer for reviewing changesets, e.g. what an
    # agent changed (`hunk diff`). Home Manager has no module for it: just
    # the package.
    pkgs.hunk
  ];
  xdg.configFile."nvim".source = live "config/nvim";

  programs.gh.enable = true;
  programs.lazygit.enable = true;

  # claude, codex and herdr come from their own flakes:
  # modules/packages/flake-packages.nix (NixOS); herdr on the Mac:
  # home/darwin.nix
}
