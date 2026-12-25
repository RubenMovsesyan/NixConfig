# The carry-in shell: my zsh, prompt, aliases, Neovim, tmux, git config
# and direnv on any machine with Nix, without changing that machine's
# home (NOTES.md, "Other Linux distros and the carry-in shell"):
#
#   nix run github:RubenMovsesyan/NixConfig#shell
#   ssh -t host nix run github:RubenMovsesyan/NixConfig#shell
#   nix run ...#shell -- -c 'command'    (one command in it, then exit)
#
# Built from the same home modules as every machine (flake.nix,
# carryShell), with no machine folder: no name or email (git asks), the
# default theme. What it does when it starts (the launcher below):
#   - a home of its own: ~/.cache/nixconfig-shell/home (or
#     $NIXCONFIG_SHELL_HOME/home), with copies of the generated dotfiles,
#     refreshed at every start. Programs' own state (shell history,
#     Neovim's plugins, direnv's cache) stays there between starts;
#     delete the folder to start fresh. NIXCONFIG_SHELL_HOME=$(mktemp -d)
#     leaves nothing behind.
#   - HOME points there, so every program reads my config, not the
#     machine's (on a shared account, someone else's). ~/.ssh is the real
#     one (linked), so ssh and git push still work.
#   - my programs first on PATH, the machine's after; then zsh.
# The dotfiles are the repo at the commit it was built from: copies, not
# live links (edits don't go back to a checkout).
{ config, lib, pkgs, inputs, ... }:

let
  # Home Manager needs to know the home folder when it builds, but here it
  # is only known when the shell starts (it depends on the machine and the
  # user). So it builds for this made-up path, and the launcher replaces
  # it with the real one in the copied files.
  placeholder = "/nixconfig-shell-home";

  # GNU tools on every platform (macOS's cp has no -T, its sed differs),
  # called by their full path: they mustn't end up on the shell's PATH,
  # ahead of the machine's own (writeShellApplication's runtimeInputs would
  # put them there).
  cp = "${pkgs.coreutils}/bin/cp";
  ln = "${pkgs.coreutils}/bin/ln";
  rm = "${pkgs.coreutils}/bin/rm";
  mkdir = "${pkgs.coreutils}/bin/mkdir";
  basename = "${pkgs.coreutils}/bin/basename";
  grep = "${pkgs.gnugrep}/bin/grep";
  sed = "${pkgs.gnused}/bin/sed";

  launcher = pkgs.writeShellApplication {
    name = "nixconfig-shell";
    text = ''
      real_home=$HOME
      base=''${NIXCONFIG_SHELL_HOME:-''${XDG_CACHE_HOME:-$HOME/.cache}/nixconfig-shell}
      home=$base/home
      ${mkdir} -p "$home"

      # The dotfiles: copies (-L: the files, not links into the Nix store),
      # writable (--no-preserve=mode: the store's are read-only; Neovim
      # writes its lock file next to its config, for one).
      ${cp} -rLT --no-preserve=mode,ownership ${config.home-files} "$home"

      # My programs: like ~/.nix-profile, a folder of links to the profile
      # Home Manager built, except the session variables file, copied so
      # the home folder can be filled in.
      profile=$home/.nix-profile
      ${rm} -rf "$profile"
      ${mkdir} -p "$profile/etc/profile.d"
      for entry in ${config.home.path}/*; do
        [ "$(${basename} "$entry")" = etc ] || ${ln} -s "$entry" "$profile/"
      done
      for entry in ${config.home.path}/etc/*; do
        [ "$(${basename} "$entry")" = profile.d ] || ${ln} -s "$entry" "$profile/etc/"
      done
      ${cp} -L --no-preserve=mode ${config.home.path}/etc/profile.d/* "$profile/etc/profile.d/"

      # The real home folder where Home Manager wrote the made-up one
      # (grep -r doesn't follow links: not into the real ~/.ssh below).
      ${grep} -rlF ${placeholder} "$home" 2>/dev/null | while read -r file; do
        ${sed} -i "s|${placeholder}|$home|g" "$file"
      done

      # ssh keys and known hosts: the machine's own (the real ~/.ssh).
      if [ -d "$real_home/.ssh" ] && [ ! -e "$home/.ssh" ]; then
        ${ln} -s "$real_home/.ssh" "$home/.ssh"
      fi

      # Start clean of the machine's own settings for the same programs:
      # XDG folders and zsh's config folder would point back into the real
      # home; the "already set up" markers would skip my session variables.
      unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME ZDOTDIR \
        __HM_SESS_VARS_SOURCED __HM_ZSH_SESS_VARS_SOURCED
      export HOME=$home
      export NIXCONFIG_SHELL=1 NIXCONFIG_REAL_HOME=$real_home
      export PATH="$profile/bin:$PATH"
      exec "$profile/bin/zsh" -l "$@"
    '';
  };
in
{
  options.my.carry.launcher = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    internal = true;
    description = "The carry-in shell's launcher (flake.nix: packages.shell, apps.shell).";
  };

  config = {
    my.carry.launcher = launcher;

    home.homeDirectory = placeholder;
    # The repo the dotfiles come from: this flake's own copy in the Nix
    # store (the commit it was built from), not a checkout (there is none).
    # Live links (`live`, home/default.nix) point into it.
    my.dotfiles.repo = "${inputs.self}";
    # No machine folder, so no ~/.nixos-local link (home/standalone.nix).
    home.file.".nixos-local".enable = false;
    # Nor drafts of skills (home/skills.nix).
    home.file."SkillSandbox".enable = false;
  };
}
