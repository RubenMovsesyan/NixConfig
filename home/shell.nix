# zsh and the terminal tools I use in every directory.
{ lib, pkgs, live, ... }:

{
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    # From my old `shell` file; Home Manager writes the setopts.
    history = {
      size = 10000;
      save = 10000;
      ignoreDups = true;
      ignoreSpace = true;
      share = true;
    };

    # replaces the zsh-bat plugin (not in nixpkgs): cat shows files with bat
    shellAliases.cat = "bat --paging=never --style=plain";

    # My own zsh files, linked live from home/config/zsh (see below).
    # Home Manager has already set up starship, zoxide, fzf, yazi and direnv.
    initContent = ''
      source ~/.config/zsh/envs
      source ~/.config/zsh/aliases
      source ~/.config/zsh/functions
      source ~/.config/zsh/shell
      source ~/.config/zsh/inputrc
      source ~/.config/zsh/update

      # Edit the command line in $EDITOR with Ctrl-X Ctrl-E
      autoload -U edit-command-line
      zle -N edit-command-line
      bindkey '^X^E' edit-command-line
    '';

    # The desktop is started by the login screen (greetd, see
    # modules/desktop/startup.nix), not by a console login: the consoles
    # (Ctrl+Alt+F2...) stay plain shells, as a fallback.
  };
  xdg.configFile."zsh".source = live "config/zsh";

  # Prompt. Stylix adds a palette named after the colour slots (base00 ...
  # base0F, roles in themes/defaults.nix), so the colours here follow the
  # theme. Settings are written as Nix; Home Manager turns them into
  # starship.toml. `''...''` is a multi-line string.
  programs.starship = {
    enable = true;
    settings = {
      format = "$directory$git_branch$python$rust$nodejs$status$character ";
      directory = {
        style = "bold base0D";
        truncation_length = 3;
        truncate_to_repo = true;
        read_only = " 󰌾";
        read_only_style = "base04";
      };
      git_branch = {
        symbol = " ";
        style = "base0E";
        format = "[$symbol$branch(:$remote_branch)]($style) ";
      };
      character = {
        success_symbol = "[❯](base08)";
        error_symbol = "[❯](base09)";
        vimcmd_symbol = "[❮](base0D)";
      };
      status = {
        symbol = "✗ ";
        style = "base09";
        format = "[$symbol]($style)";
        disabled = false;
      };
      python = { symbol = " "; style = "base0F"; format = "[$symbol($version )]($style)"; };
      rust = { symbol = " "; style = "base09"; format = "[$symbol($version )]($style)"; };
      nodejs = { symbol = " "; style = "base0B"; format = "[$symbol($version )]($style)"; };
      golang = { symbol = " "; style = "base0C"; format = "[$symbol($version )]($style)"; };
      docker_context = { symbol = " "; style = "base0F"; format = "[$symbol$context]($style) "; };
      jobs = { symbol = ""; style = "base0A"; format = "[$symbol$number]($style) "; };
    };
  };

  # zoxide replaces `cd` (also gives `cdi` for interactive picking).
  programs.zoxide = {
    enable = true;
    options = [ "--cmd" "cd" ];
  };

  # Ctrl-R history search, Ctrl-T file search, Alt-C directory jump.
  programs.fzf.enable = true;

  programs.bat.enable = true;

  # File manager; `y` opens it and cds to wherever you quit it.
  programs.yazi = {
    enable = true;
    shellWrapperName = "y";
  };
  # Its colours (theme.toml) come from Stylix.
  xdg.configFile."yazi/yazi.toml".source = live "config/yazi/yazi.toml";

  programs.btop.enable = true;
  # Every graphics card, NVIDIA too. btop reads AMD and Intel chips from
  # the kernel, but NVIDIA cards only through the driver's library
  # (libnvidia-ml), which it loads while running. On NixOS the driver's
  # libraries are in /run/opengl-driver/lib, where a program only looks
  # if it was built to: nixpkgs' btop does with cudaSupport (it adds that
  # folder to the program's library path; no CUDA is pulled in).
  # .override: the same package with some of its build inputs changed.
  # lib.mkIf: Linux only (the Mac has no such folder).
  programs.btop.package = lib.mkIf pkgs.stdenv.hostPlatform.isLinux
    (pkgs.btop.override { cudaSupport = true; });
  # Its colours: the "stylix" theme Stylix writes (btop.conf picks it).
  xdg.configFile."btop/btop.conf".source = live "config/btop/btop.conf";

  programs.tmux.enable = true;
  # Its colours: tmux/theme.conf (home/theming/default.nix), which
  # tmux.conf reads.
  xdg.configFile."tmux/tmux.conf".source = live "config/tmux/tmux.conf";

  home.packages = with pkgs; [
    eza # `ls` aliases in home/config/zsh/aliases
    fd
    ripgrep
    jq
    dust # disk usage as a tree (a nices `du`)

    # Used by the shell functions in home/config/zsh/fns
    ffmpeg # video transcoding
    imagemagick # image conversion (magick)

    # yazi: file previews (shown as images in foot) and menu actions
    ffmpegthumbnailer # video thumbnails
    poppler-utils # PDF previews
    _7zz # archive previews and extraction (7-Zip)
    mediainfo # "Show media info"
    exiftool # "Show EXIF"
  ]
  # lib.optionals: the list if the condition holds, else [ ]. Linux only:
  ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    parted # format-drive
  ];
}
