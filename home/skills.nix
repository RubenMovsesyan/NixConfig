# The `skills` command (home/skills.py): skills and plugins from other
# repositories, chosen per machine, and the sandbox for drafts (NOTES.md,
# "Personal skills, skill repos and plugins"). My permanent skills are in
# this repo instead: home/agents.nix links those.
#
# Nix only holds the list. The script clones the repos and links what's in
# them, so skills can be edited in place, updated without a rebuild, and
# come from private repos (my own git login).
{ config, lib, pkgs, ... }:

let
  # writeShellScriptBin: a package with one script in bin/. It runs the live
  # skills.py from the checkout, with Python from Nix (no machine has one
  # globally). The PATH additions come last, so the machine's own git and ssh
  # win (macOS's ssh knows the keychain); they're for the rebuild, which
  # runs this with almost nothing on PATH.
  skills = pkgs.writeShellScriptBin "skills" ''
    export PATH="$PATH:$HOME/.nix-profile/bin:/etc/profiles/per-user/$(${pkgs.coreutils}/bin/id -un)/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/bin:/bin:${lib.makeBinPath [ pkgs.git pkgs.openssh pkgs.bash ]}"
    exec ${pkgs.python3}/bin/python3 ${config.my.dotfiles.repo}/home/skills.py "$@"
  '';

  # One entry of my.skills.repos. types.submodule: a set with options of its
  # own, each with its type and default.
  repo = lib.types.submodule {
    options = {
      url = lib.mkOption {
        # strMatching: a string that fits this pattern (SSH only: my rule
        # for every git remote; `rebuild` refuses anything else).
        type = lib.types.strMatching "(git@|ssh://).+";
        description = "What to clone, over SSH: git@github.com:<owner>/<repo>.git.";
      };
      ref = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Branch to follow; null: the repo's default one.";
      };
      use = lib.mkOption {
        type = lib.types.enum [ "skills" "plugins" ];
        default = "skills";
        description = "Link its skills, or install its plugins (skills plus agents, hooks, MCP servers).";
      };
      include = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Only these skills or plugins, by name; empty: all.";
      };
      exclude = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "All but these.";
      };
      paths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Folders to look for skills in; empty: skills/ and plugins/*/skills/.";
      };
    };
  };
in
{
  options.my.skills.repos = lib.mkOption {
    # attrsOf: any names (here: what I call each repo), each with a `repo`.
    type = lib.types.attrsOf repo;
    default = { };
    example = {
      trailofbits = { url = "git@github.com:trailofbits/skills.git"; include = [ "some-skill" ]; };
    };
    description = "Repositories with agent skills or plugins for this machine (set in ~/.nixos-local/home/skills.nix).";
  };

  config = {
    home.packages = [ skills ];
    xdg.configFile."nixconfig/skills.json".text = builtins.toJSON { inherit (config.my.skills) repos; };

    # Drafts: outside any git repo, with a link in my home.
    home.file."SkillSandbox".source = config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/.local/share/agents/sandbox";

    # Before Home Manager makes its links: clear the way in the two skills
    # folders. Only links are removed, never files or folders:
    #   - ~/.claude/skills as one link to ~/.agents/skills (an older setup):
    #     Claude Code gets a folder of its own, since plugins go only there
    #   - a skill of ours that is still a link to somewhere else. Home
    #     Manager would keep it as <skill>.hm-backup, a second copy of the
    #     skill as far as agents can see. Its own links point into /nix/store.
    home.activation.clearOldSkillLinks = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      if [ -L "$HOME/.claude/skills" ] && [ "$(readlink "$HOME/.claude/skills")" = "$HOME/.agents/skills" ]; then
        run rm "$HOME/.claude/skills"
      fi
      ${lib.concatMapStrings (path: ''
        if [ -L "$HOME/${path}" ]; then
          case $(readlink "$HOME/${path}") in
            /nix/store/*) ;;
            *) run rm "$HOME/${path}" ;;
          esac
        fi
      '') (lib.filter (path: lib.hasPrefix ".agents/skills/" path || lib.hasPrefix ".claude/skills/" path)
        (lib.attrNames config.home.file))}
    '';

    # After the links are made: clone and link the repos' skills. `|| true`:
    # being offline mustn't stop a rebuild; it says what it couldn't do.
    home.activation.syncSkills = lib.hm.dag.entryAfter [ "linkGeneration" "installPackages" ] ''
      run ${skills}/bin/skills sync < /dev/null || true
    '';
  };
}
