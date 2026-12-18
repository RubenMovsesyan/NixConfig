# Agent skills: instructions for coding agents (Claude Code, Codex) on how
# to work with this system. Each skill is a folder with a SKILL.md (when to
# use it, then how) and topic files (agents/skills/ in the repo; NOTES.md,
# "Agent skills").
#
# Every file is linked live into both places agents look:
#   ~/.agents/skills/<skill>/   (Codex, and the shared convention)
#   ~/.claude/skills/<skill>/   (Claude Code)
# File by file, not whole folders, so that
#   - the generated files below can sit in the same folders, and
#   - skills installed from elsewhere can sit next to ours.
# Editing a skill applies at once (live links); a NEW file needs a rebuild
# to get its link.
{ config, lib, pkgs, options, osConfig, liveRepo, ... }:

let
  reference = import ../agents/reference.nix { inherit lib; };

  skills = ../agents/skills;
  # Every file under agents/skills, as "nixos-system/SKILL.md".
  #   lib.filesystem.listFilesRecursive: every file in a folder, as paths.
  #   toString turns a path into text, so the folder's part can be cut off.
  files = map (path: lib.removePrefix "${toString skills}/" (toString path))
    (lib.filesystem.listFilesRecursive skills);

  theme = osConfig.my.themeSettings;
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
  ipc = pkgs.runCommand "quickshell-ipc.md" { qml = ./config/quickshell; } ''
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

  # path under agents/skills -> a home.file entry. Checked against the list
  # in agents/reference.nix (the flake's skills check uses it).
  generated = {
    "nixos-system/options.md".text = ''
      # The my.* options (generated at the last rebuild)

      Set them for this machine in /etc/nixos/settings.nix (sudo: ask the
      user), or change their defaults in the file that declares them.
      **here** is the value on this machine.

      ## System (NixOS)

      ${osConfig.my.agents.systemOptions}
      ## The user's (Home Manager)

      ${reference.options options.my config}
    '';

    "theming/current.md".text = ''
      # The current theme (generated at the last rebuild)

      `my.theme = "${osConfig.my.theme}"`: ${theme.name or osConfig.my.theme}, ${theme.polarity}.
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

    "shell-ipc/ipc.md".source = ipc;
  };

  destinations = [ ".agents/skills" ".claude/skills" ];
in
{
  # The list in agents/reference.nix and the files made here must agree.
  assertions = [{
    assertion = lib.sort lib.lessThan (lib.attrNames generated)
      == lib.sort lib.lessThan reference.generated;
    message = "home/agents.nix and agents/reference.nix list different generated skill files.";
  }];

  # One entry per file and destination:
  #   ".agents/skills/desktop/SKILL.md" = { source = <live link>; };
  # lib.listToAttrs turns [ { name; value; } ... ] into an attribute set;
  # lib.concatMap runs the function for each destination and joins the lists.
  home.file = lib.listToAttrs (lib.concatMap
    (dir:
      map (f: lib.nameValuePair "${dir}/${f}" { source = liveRepo "agents/skills/${f}"; }) files
      ++ lib.mapAttrsToList (f: entry: lib.nameValuePair "${dir}/${f}" entry) generated)
    destinations);
}
