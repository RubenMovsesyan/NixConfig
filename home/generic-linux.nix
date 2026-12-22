# A Linux distro that isn't NixOS (Ubuntu, ...): Home Manager on its own
# (flake.nix, mkLinux; NOTES.md, "Other Linux distros"), on top of
# home/default.nix and home/standalone.nix. The distro stays as it is:
# apt and its programs keep working for every user; only my home changes.
#
# Which programs I get: Nix's folders come first on my PATH (Nix's
# installer puts them there), /usr/bin and the rest after. So a program
# both have comes from Nix for me (and from apt for everyone else), and
# what only the distro has (systemctl, apt, the server's own software)
# still works. Programs installed outside both: my.extraPath (home/my.nix).
{ config, lib, pkgs, ... }:

let
  profile = config.home.profileDirectory; # ~/.nix-profile: my Nix programs
in
{
  # Home Manager's settings for a non-NixOS distro: Nix's profile on PATH,
  # the distro's terminfo, zsh's system functions, XDG data folders.
  targets.genericLinux.enable = true;
  # Graphics drivers for Nix's GUI programs (a /run/opengl-driver set up
  # with sudo): only with our desktop. In the terminal there's nothing to
  # draw, and it would ask for that sudo step after every switch.
  targets.genericLinux.gpu.enable = config.my.desktop.enable;

  # bootstrap.sh writes the real home folder to settings.nix when it isn't
  # /home/<user> (lib.mkDefault: settings.nix wins).
  home.homeDirectory = lib.mkDefault "/home/${config.my.user.name}";

  # ---- bash hands over to Nix's zsh ----
  # The account's login shell stays the distro's bash: no root edit of
  # /etc/shells, and if Nix ever breaks, logging in still works (bash, as
  # before). Home Manager writes ~/.bashrc, ~/.profile and ~/.bash_profile;
  # the old ones are kept as *.hm-backup (bootstrap.sh).
  programs.bash = {
    enable = true;
    # bashrcExtra runs in EVERY bash, before the "interactive only" part:
    # also for commands run over SSH without a shell (`ssh host git ...`,
    # rsync, scp), which start a non-interactive bash. Ubuntu's own
    # /etc/bash.bashrc stops before Nix's lines in that case, so without
    # this they'd get apt's programs.
    bashrcExtra = ''
      . "${pkgs.nix}/etc/profile.d/nix.sh"
      . "${profile}/etc/profile.d/hm-session-vars.sh"
      # My scripts (rebuild, ...) and programs installed into ~/.local/bin
      # (Devin): zsh adds it in its own setup (config/zsh/envs), bash here.
      case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH" ;; esac
    '';
    # A login shell (an SSH session, a console login) becomes Nix's zsh:
    # `exec` replaces bash with it. Not for `bash` typed by hand, a script,
    # or when zsh is missing (then bash stays, as before). To get bash
    # once: NIXCONFIG_BASH=1 (e.g. `ssh -t host NIXCONFIG_BASH=1 bash -l`).
    initExtra = lib.mkAfter ''
      if shopt -q login_shell && [ -z "''${NIXCONFIG_BASH:-}" ] && [ -x "${profile}/bin/zsh" ]; then
        exec "${profile}/bin/zsh" -l
      fi
    '';
  };

  # The desktop on another distro isn't built yet (NOTES.md, "Other Linux
  # distros"): say so if this machine asks for it, and set up the terminal.
  warnings = lib.optional config.my.desktop.enable
    "my.desktop.enable: the desktop on a distro other than NixOS isn't built yet; this machine gets the terminal environment only.";
}
