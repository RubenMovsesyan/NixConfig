# zsh and the terminal tools I use in every directory.
{ pkgs, live, ... }:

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

      # Edit the command line in $EDITOR with Ctrl-X Ctrl-E
      autoload -U edit-command-line
      zle -N edit-command-line
      bindkey '^X^E' edit-command-line
    '';

    # Login shell on the first console (tty1): start the desktop.
    # Any other console stays a plain shell, as a fallback.
    profileExtra = ''
      if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = 1 ] && command -v start-hyprland >/dev/null; then
        # Tell systemd's user services which login session this is (the
        # polkit agent, Soteria, needs it to register for this session).
        systemctl --user import-environment XDG_SESSION_ID
        exec start-hyprland
      fi
    '';
  };
  xdg.configFile."zsh".source = live "config/zsh";

  # Prompt. Its config file comes from the theme (home/theme.nix).
  programs.starship.enable = true;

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
  xdg.configFile."yazi/yazi.toml".source = live "config/yazi/yazi.toml";

  programs.btop.enable = true;
  xdg.configFile."btop/btop.conf".source = live "config/btop/btop.conf";

  programs.tmux.enable = true;
  xdg.configFile."tmux/tmux.conf".source = live "config/tmux/tmux.conf";

  home.packages = with pkgs; [
    eza # `ls` aliases in home/config/zsh/aliases
    fd
    ripgrep
    jq

    # Used by the shell functions in home/config/zsh/fns
    ffmpeg # video transcoding
    imagemagick # image conversion (magick)
    parted # format-drive

    # yazi: file previews (shown as images in foot) and menu actions
    ffmpegthumbnailer # video thumbnails
    poppler-utils # PDF previews
    _7zz # archive previews and extraction (7-Zip)
    mediainfo # "Show media info"
    exiftool # "Show EXIF"
  ];
}
