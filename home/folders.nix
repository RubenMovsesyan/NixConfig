# The home folder's own folders (NOTES.md, "Home folder layout").
#
#   Documents  Downloads  Pictures  Videos   the usual ones
#   Projects   code and other projects (where they usually go; not a rule)
#   Scratch    things to keep across boots for a while that may be wiped
#              any time; never cleaned automatically. (/tmp is for what
#              needn't survive a boot.)
#   Games      Heroic's and Lutris' installs (both default to ~/Games)
#
# Screenshots go to Pictures/Screenshots, recordings to Videos/Recordings
# (home/bin/screenshot, record).
{ config, lib, ... }:

let
  home = config.home.homeDirectory;
  # The sidebar bookmarks, in order (file:// links, as GTK writes them).
  bookmarks = [ "Documents" "Downloads" "Pictures" "Videos" "Projects" "Scratch" "Games" ];
in
{
  # ~/.nixos-local: a hidden link to this machine's own settings,
  # /etc/nixos/local (modules/system/machine-local.nix). mkOutOfStoreSymlink:
  # a link straight to that folder, not a copy in the Nix store.
  home.file.".nixos-local".source = config.lib.file.mkOutOfStoreSymlink "/etc/nixos/local";

  # xdg.userDirs writes ~/.config/user-dirs.dirs: where apps find "the
  # Downloads folder" etc. (a browser's downloads, a file picker's
  # shortcuts). createDirectories makes any that are missing at each
  # switch; setSessionVariables also exports them as $XDG_<NAME>_DIR.
  # null = no such folder (Music, Desktop, Public, Templates).
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    setSessionVariables = true;
    documents = "${home}/Documents";
    download = "${home}/Downloads";
    pictures = "${home}/Pictures";
    videos = "${home}/Videos";
    projects = "${home}/Projects";
    music = null;
    desktop = null;
    publicShare = null;
    templates = null;
    # Folders the standard doesn't name: $XDG_SCRATCH_DIR, $XDG_GAMES_DIR.
    extraConfig = {
      SCRATCH = "${home}/Scratch";
      GAMES = "${home}/Games";
    };
  };

  # The file manager's sidebar (Nautilus reads ~/.config/gtk-3.0/bookmarks).
  # Written only when there is no list yet: after that it's mine to change
  # in Nautilus (decided 2026-12-17), so this isn't a home.file link.
  #   home.activation: a shell snippet run at each switch; entryAfter
  #   orders it after Home Manager has written its files. `run` makes a
  #   command print instead of act during a dry run.
  home.activation.gtkBookmarks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    file="${config.xdg.configHome}/gtk-3.0/bookmarks"
    if [ ! -e "$file" ]; then
      run mkdir -p "$(dirname "$file")"
      run tee "$file" > /dev/null <<'EOF'
    ${lib.concatMapStrings (name: "file://${home}/${name}\n") bookmarks}EOF
    fi
  '';
}
