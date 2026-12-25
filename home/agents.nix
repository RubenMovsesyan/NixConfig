# Agent skills: instructions for coding agents (Claude Code, Codex) on how
# to work with this system. Each skill is a folder with a SKILL.md (when to
# use it, then how) and topic files (agents/skills/ in the repo; NOTES.md,
# "Agent skills").
#
# Each skill folder is linked live, as a whole, into both places agents
# look (on the Mac only the skills that apply there: the others are about
# NixOS and the Linux desktop):
#   ~/.agents/skills/<skill>  (Codex, and the shared convention)
#   ~/.claude/skills/<skill>  (Claude Code)
# so editing or adding a file in the repo applies at once. Skills
# installed from elsewhere sit next to them.
#
# My own permanent skills (agents/personal/skills/: not about this system,
# just ones I use everywhere) are linked the same way, on every machine
# (those in `macOnly` below: only on Macs)
# (NOTES.md, "Personal skills, skill repos and plugins").
#
# Plus one skill made here at each rebuild, `this-machine`: facts generated
# from the configuration (the my.* options and this machine's values, the
# theme, the bar's commands, the home folders). It lists this machine's
# settings, so it can't live in the (public) repo: it's a folder in the
# Nix store, linked the same way.
{ config, lib, pkgs, options, osConfig, inputs, liveRepo, ... }:

let
  reference = import ../agents/reference.nix { inherit lib; };

  # osConfig: the NixOS configuration Home Manager is part of; null where
  # Home Manager runs on its own (the Mac, another distro: flake.nix,
  # mkHome).
  nixos = osConfig != null;
  mac = pkgs.stdenv.hostPlatform.isDarwin;

  # The skill folders in one folder: builtins.readDir gives
  # { name = "directory" | "regular" | ...; }, keep the folders' names.
  foldersIn = dir: lib.attrNames
    (lib.filterAttrs (_: kind: kind == "directory") (builtins.readDir dir));
  skills = if nixos then foldersIn ../agents/skills else [ "projects" ];
  # My own skills that only work on a Mac (they need Xcode).
  macOnly = [ "ios-cpp-app" ];
  personalSkills = lib.filter (skill: mac || !lib.elem skill macOnly)
    (foldersIn ../agents/personal/skills);

  theme = config.my.themeSettings;
  # Where the machine's own Home Manager files are (flake.nix).
  localDir = if nixos then "/etc/nixos/local" else "~/.config/nixconfig-machine/local";
  roles = {
    base00 = "background"; base01 = "surfaces (popups)"; base02 = "selection";
    base03 = "comments, muted"; base04 = "dim text"; base05 = "text";
    base06 = "bright text"; base07 = "brightest text"; base08 = "\"red\", errors";
    base09 = "\"orange\", warnings"; base0A = "warm highlight"; base0B = "\"green\"";
    base0C = "teal"; base0D = "THE ACCENT"; base0E = "purple"; base0F = "second accent";
  };

  # The bar's IPC commands, read from the QML: every `IpcHandler` block's
  # target and functions. runCommand: a build step that runs a shell script
  # and keeps what it writes to $out (here a Markdown file).
  ipc = pkgs.runCommand "ipc.md" { qml = ./config/quickshell; } ''
    {
      echo "# Quickshell IPC commands (generated from the QML at the last rebuild)"
      echo
      echo 'Run as `qs ipc call <target> <function> [args...]`; the live list: `qs ipc show`.'
      echo
      cd "$qml"
      find . -name '*.qml' | sort | while read -r f; do
        awk -v file="''${f#./}" '
          # Inside an IpcHandler block: count braces to know where it ends
          # (gsub returns how many it replaced; replacing { with { counts).
          /IpcHandler *\{/ { inside = 1; depth = 0; target = "" }
          inside {
            if (target == "" && match($0, /target: *"[^"]+"/)) {
              target = substr($0, RSTART, RLENGTH); sub(/target: *"/, "", target); sub(/"$/, "", target)
            }
            if (match($0, /function [A-Za-z0-9_]+\([^)]*\)(: *[a-z]+)?/)) {
              sig = substr($0, RSTART + 9, RLENGTH - 9)
              name = sig; sub(/\(.*/, "", name)
              args = sig; sub(/^[^(]*\(/, "", args); sub(/\).*/, "", args)
              ret = ""; if (match(sig, /\): *[a-z]+$/)) { ret = substr(sig, RSTART + 2); gsub(/ /, "", ret) }
              gsub(/: *[a-z]+/, "", args); gsub(/, */, "> <", args)
              line = "- `qs ipc call " target " " name (args == "" ? "" : " <" args ">") "`"
              if (ret != "" && ret != "void") line = line " → prints: " ret
              print line "  (" file ")"
            }
            depth += gsub(/\{/, "{") - gsub(/\}/, "}")
            if (depth <= 0) inside = 0
          }
        ' "$f"
      done
    } > $out
  '';

  # The home folders (home/folders.nix: Linux only), for the skill.
  homeFolders = let dirs = config.xdg.userDirs; in ''
  ## Home folders

  | Folder | For |
  |---|---|
  | `${dirs.documents}` | documents |
  | `${dirs.download}` | downloads (browsers save here) |
  | `${dirs.pictures}` | pictures; screenshots in `Screenshots/` |
  | `${dirs.videos}` | videos; screen recordings in `Recordings/` |
  | `${dirs.projects}` | projects and code: where they usually go (not a rule) |
  | `${dirs.extraConfig.SCRATCH}` | things to keep across boots for a while that **may be wiped any time**: put temporary work you want to survive a reboot here. Never cleaned automatically, but nothing here is precious. |
  | `${dirs.extraConfig.GAMES}` | game installs (Heroic, Lutris) |
  | `/tmp` | things that needn't survive a boot (cleared at boot) |

  Shell variables: `$XDG_DOCUMENTS_DIR`, `$XDG_DOWNLOAD_DIR`,
  `$XDG_PICTURES_DIR`, `$XDG_VIDEOS_DIR`, `$XDG_PROJECTS_DIR`,
  `$XDG_SCRATCH_DIR`, `$XDG_GAMES_DIR`.

  '';

  # The generated skill's files. pkgs.writeText: a file in the Nix store
  # with this text; pkgs.linkFarm: a folder of links to such files.
  thisMachine = pkgs.linkFarm "this-machine-skill" ([
    {
      name = "SKILL.md";
      path = pkgs.writeText "SKILL.md" ''
        ---
        name: this-machine
        description: >
          Facts about this particular machine, generated from its
          configuration at the last rebuild: every my.* option with its value
          here, the current theme's colours and settings, ${if nixos
            then "the desktop bar's IPC commands, and the home folders (what Scratch, Projects and Games are for). Read alongside nixos-system, theming and shell-ipc when the exact current value matters."
            else if mac then "and how this Mac is set up (what Nix manages, what Homebrew does)."
            else "and how this machine is set up (a Linux distro with Home Manager only: what Nix manages, what the distro does)."}
        ---

        # This machine (generated at the last rebuild: don't edit)

        ${if nixos then "Host `${osConfig.networking.hostName}`, NixOS ${osConfig.system.nixos.release}"
          else if mac then ''
            macOS, with Home Manager only: Nix manages this user's dotfiles,
            the tools they configure (zsh, starship, tmux, Neovim, fzf, ...) and
            project environments (`nix develop`, direnv). Other software,
            global tools included (Claude Code, Codex, apps), comes from
            Homebrew: `brew install`. Compilers and interpreters belong in a
            project's flake (the projects skill), not Homebrew. A program
            installed by its own installer (not Homebrew) is on PATH only if
            listed by full path in `my.programs` (~/.nixos-local/home/
            programs.nix): ~/.local/bin isn't on PATH. Apply changes with
            `rebuild` (home-manager switch, no sudo); `nixconfig-update` does
            whatever is out of date (pull, rebuild, push; a new shell shows
            when something is)''
          else ''
            A Linux distro that isn't NixOS, with Home Manager only: Nix
            manages this user's dotfiles, the tools they configure (zsh,
            starship, tmux, Neovim, fzf, ...) and project environments (`nix
            develop`, direnv). Nix's programs come first on PATH; the
            distro's (apt, /usr/bin) are the fallback, and are what other
            users of this machine and `sudo` get. Don't install or remove
            system packages (apt) without the user's OK: other people may
            use this machine. Compilers and interpreters belong in a
            project's flake (the projects skill). Programs installed
            outside Nix (by their own installer, e.g. into ~/.local/bin) are
            on PATH only if listed by full path in `my.programs`
            (~/.nixos-local/home/programs.nix): ~/.local/bin isn't on
            PATH. Apply changes with `rebuild` (home-manager switch, no sudo); `nixconfig-update` does
            whatever is out of date (pull, rebuild, push; a new shell shows
            when something is)''},
        config checked out at `${config.my.dotfiles.repo}` ($NIXCONFIG).

        - [options.md](options.md): every `my.*` option, its default, where
          it's declared, and its value here.
        - [theme.md](theme.md): the current theme.
        ${lib.optionalString nixos "- [ipc.md](ipc.md): the bar's `qs ipc call` commands."}

        ${lib.optionalString nixos homeFolders}
        ## This machine's own settings

        In `${localDir}` (`~/.nixos-local`; ${if nixos then "how: the machine-local skill" else "every `home/*.nix` there is a Home Manager module of this machine's own; `rebuild` commits it first"}). Its files at the last rebuild:
        ${if config.my.machineLocal.files == [ ] then "none yet."
          else lib.concatMapStrings (f: "\n- `${f}`") config.my.machineLocal.files}
      '';
    }
    {
      name = "options.md";
      path = pkgs.writeText "options.md" ''
        # The my.* options (generated at the last rebuild)

        Set them for this machine in a file in ${localDir}
        (${if nixos then "the machine-local skill; /etc/nixos" else "~/.config/nixconfig-machine"}/settings.nix holds
        bootstrap's answers), or change their defaults in the file that
        declares them. **here** is the value on this machine.

        ${lib.optionalString nixos ''
          ## System (NixOS)

          ${osConfig.my.agents.systemOptions}
        ''}
        ## The user's (Home Manager)

        ${reference.options options.my config}
      '';
    }
    {
      name = "theme.md";
      path = pkgs.writeText "theme.md" ''
        # The current theme (generated at the last rebuild)

        `my.theme = "${config.my.theme}"`: ${theme.name or config.my.theme}, ${theme.polarity}.
        Available: ${lib.concatMapStringsSep ", " (t: "`${t}`")
          (lib.attrNames (lib.filterAttrs (_: kind: kind == "directory") (builtins.readDir ../themes)))}.

        | Slot | Colour | Role |
        |---|---|---|
        ${lib.concatMapStrings (slot: "| ${slot} | #${theme.colors.${slot}} | ${roles.${slot}} |\n")
          (lib.attrNames roles)}
        Fonts: ${lib.concatStringsSep "; " (lib.mapAttrsToList (k: f: "${k} ${f.name}")
          (lib.filterAttrs (_: f: f ? name) theme.fonts))}.
        Sizes: ${builtins.toJSON theme.fonts.sizes}.
        Look: ${builtins.toJSON theme.look}.
        Opacity: ${builtins.toJSON theme.opacity}.
      '';
    }
  ] ++ lib.optional nixos { name = "ipc.md"; path = ipc; });

  destinations = [ ".agents/skills" ".claude/skills" ];
in
{
  # rtk: shortens the output of commands (git, tests, builds) before an agent
  # reads it, which saves tokens. From nixos-unstable, where it's newer:
  # legacyPackages.<system> is a nixpkgs flake's whole package set
  # (pkgs.unstable, modules/packages/unstable.nix, exists only on NixOS).
  # Agents use it through a hook in their own settings, which they also write
  # themselves, so not made here: `rtk init -g` once per machine (Claude
  # Code; add `--codex` for Codex).
  home.packages = [
    inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.rtk
  ];

  # One entry per skill and destination:
  #   ".agents/skills/desktop" = { source = <live link to the repo's folder>; };
  # lib.listToAttrs turns [ { name; value; } ... ] into an attribute set;
  # lib.concatMap runs the function for each destination and joins the lists.
  home.file = lib.listToAttrs (lib.concatMap
    (dir:
      map (skill: lib.nameValuePair "${dir}/${skill}" { source = liveRepo "agents/skills/${skill}"; }) skills
      ++ map (skill: lib.nameValuePair "${dir}/${skill}" { source = liveRepo "agents/personal/skills/${skill}"; }) personalSkills
      ++ [ (lib.nameValuePair "${dir}/this-machine" { source = thisMachine; }) ])
    destinations);
}
