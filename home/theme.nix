# Theme settings for every machine. Stylix itself is set up by
# modules/desktop/theme.nix (NixOS) or home/darwin.nix (Mac); what Stylix
# doesn't theme on Linux is in home/theming/.
{ config, ... }:

{
  # Neovim keeps its own colour scheme (its LazyVim config).
  stylix.targets.neovim.enable = false;

  # tmux's config is a live file (home/config/tmux/tmux.conf), so Stylix's
  # colours, which it adds to Home Manager's generated tmux.conf, go to a
  # file of their own that tmux.conf reads.
  xdg.configFile."tmux/theme.conf".text = config.programs.tmux.extraConfig;
}
