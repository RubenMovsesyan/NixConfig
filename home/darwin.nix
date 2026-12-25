# The Mac's own part of my user's setup, on top of home/default.nix (what
# every machine shares). The Mac runs Home Manager on its own, without a
# system configuration (flake.nix, mkMac; NOTES.md, "macOS"):
#   - Nix: my dotfiles, the tools they configure (shared with Linux) and
#     project environments (nix develop, direnv).
#   - Homebrew: every other program, installed with `brew install` when I
#     want: apps (Ghostty, AeroSpace, ...), Claude Code, Codex, other CLIs.
#     Programs from Homebrew can still have their config here (Ghostty,
#     AeroSpace below).
#   - The exception: herdr, from its own flake (below), so the Mac has the
#     same version as the NixOS machines.
{ config, lib, pkgs, inputs, live, ... }:

{
  # Stylix, the home-manager command and ~/.nixos-local: home/standalone.nix
  # (shared with other Linux distros).
  home.homeDirectory = "/Users/${config.my.user.name}";

  # herdr, from its own flake (flake.nix), as on NixOS
  # (modules/packages/flake-packages.nix, which the Mac doesn't load).
  # Update: `nix flake update herdr`, then `rebuild`.
  home.packages = [
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.herdr
  ];

  # Terminal: Ghostty, installed by Homebrew (`brew install --cask
  # ghostty`): package = null writes the config without installing it. Its
  # font and colours come from the theme (Stylix). Linux uses foot instead
  # (home/desktop.nix); each machine gets only its own terminal's config.
  # All options: `ghostty +show-config --default --docs`.
  programs.ghostty = {
    enable = true;
    package = null;
    settings = {
      window-padding-x = 8;
      window-padding-y = 8;
      mouse-hide-while-typing = true;
      # Ghostty's own default size on macOS, as before this config. Stylix
      # would set 14.67 (the theme's 11 pt terminal size, converted for
      # Linux screens). lib.mkForce: this value wins over Stylix's.
      font-size = lib.mkForce 13;
    };
  };

  # AeroSpace (tiling window manager, from Homebrew): its config, linked live.
  home.file.".aerospace.toml".source = live "config/aerospace/aerospace.toml";

  programs.zsh.initContent = ''
    # Homebrew's programs, AFTER Nix's: a tool this config sets up comes
    # from Nix even if Homebrew has it too. (`brew shellenv` would put
    # Homebrew first.)
    export HOMEBREW_PREFIX=/opt/homebrew
    export HOMEBREW_CELLAR=/opt/homebrew/Cellar
    export HOMEBREW_REPOSITORY=/opt/homebrew
    export PATH="$PATH:/opt/homebrew/bin:/opt/homebrew/sbin"
    export INFOPATH="/opt/homebrew/share/info:''${INFOPATH:-}"

    # The SSH key's passphrase comes from Apple's keychain: add the key to
    # macOS's own ssh-agent (started by launchd for every login).
    [[ -f ~/.ssh/id_ed25519 ]] && /usr/bin/ssh-add --apple-use-keychain ~/.ssh/id_ed25519 &> /dev/null
  '';
}
