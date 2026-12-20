# The Mac's own part of my user's setup, on top of home/default.nix (what
# every machine shares). The Mac runs Home Manager on its own, without a
# system configuration (flake.nix, mkMac; NOTES.md, "macOS"):
#   - Nix: my dotfiles, the tools they configure (shared with Linux) and
#     project environments (nix develop, direnv).
#   - Homebrew: every other program, installed with `brew install` when I
#     want: apps (Ghostty, AeroSpace, ...), Claude Code, Codex, other CLIs.
#     Programs from Homebrew can still have their config here (Ghostty,
#     AeroSpace below).
{ config, lib, pkgs, inputs, live, ... }:

let
  themes = import ../themes/load.nix { inherit lib pkgs; };
in
{
  # Stylix's Home Manager module: on NixOS the system's Stylix adds it; here
  # we add it ourselves, with the same theme settings (themes/load.nix),
  # minus the mouse cursor: macOS draws its own (removeAttrs: the set
  # without those names).
  imports = [ inputs.stylix.homeModules.stylix ];
  # Stylix also writes config for some apps whether or not they're
  # installed; none of these is used on the Mac. (`stylix = <a set>` and
  # `stylix.targets = ...` can't both be written in one module, so `//`
  # adds targets to the set.)
  stylix = removeAttrs (themes.stylix config.my.themeSettings) [ "cursor" ] // {
    targets = lib.genAttrs [ "gtk" "blender" "forge" "gdu" "vencord" ]
      (_: { enable = false; });
  };

  # Whose home this is: the machine's settings.nix sets my.user.name.
  home.username = config.my.user.name;
  home.homeDirectory = "/Users/${config.my.user.name}";

  # The `home-manager` command, which `rebuild` uses (home-manager switch),
  # and `home-manager generations` to see or go back to an older one.
  programs.home-manager.enable = true;
  # No "N unread news items" after every switch (`home-manager news`
  # still shows them).
  news.display = "silent";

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

  # ~/.nixos-local: this Mac's own Home Manager files, as on Linux
  # (home/folders.nix). On the Mac they're in my home, not /etc/nixos:
  # ~/.config/nixconfig-machine (flake.nix, mkMac).
  home.file.".nixos-local".source = config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/.config/nixconfig-machine/local";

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
