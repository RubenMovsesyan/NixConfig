# Viewers and players, and which app opens which kind of file (default
# apps). Decided together on 2026-12-17 (NOTES.md, "Missing compared to
# Omarchy", step 4).
{ lib, pkgs, ... }:

let
  # Every file has a MIME type ("application/pdf", "image/png", and
  # "inode/directory" for folders). `open app [ types ]` makes
  # { "image/png" = app; "image/jpeg" = app; ... }: lib.genAttrs builds an
  # attribute set from a list of names and a function giving each value.
  open = app: types: lib.genAttrs types (_: app);

  images = [
    "image/png" "image/jpeg" "image/gif" "image/webp" "image/avif"
    "image/heif" "image/heic" "image/jxl" "image/bmp" "image/tiff"
    "image/svg+xml" "image/x-icon" "image/vnd.microsoft.icon" "image/x-portable-pixmap"
  ];
  video = [
    "video/mp4" "video/x-matroska" "video/webm" "video/quicktime"
    "video/x-msvideo" "video/mpeg" "video/ogg" "video/x-flv" "video/3gpp"
    "video/mp2t" "video/x-ms-wmv"
  ];
  audio = [
    "audio/mpeg" "audio/mp4" "audio/aac" "audio/flac" "audio/x-flac"
    "audio/ogg" "audio/opus" "audio/wav" "audio/x-wav" "audio/webm"
    "audio/x-m4a" "audio/x-aiff" "audio/x-ms-wma" "audio/x-matroska"
  ];
  text = [
    "text/plain" "text/markdown" "text/x-markdown" "text/csv" "text/x-log"
    "text/x-c" "text/x-csrc" "text/x-chdr" "text/x-c++" "text/x-c++src" "text/x-c++hdr"
    "text/x-python" "text/x-script.python" "text/rust" "text/x-rust"
    "text/x-shellscript" "application/x-shellscript" "text/x-lua" "text/x-nix"
    "text/x-makefile" "text/x-cmake" "text/css" "text/javascript"
    "application/javascript" "application/json" "application/toml"
    "application/x-yaml" "application/yaml" "application/xml" "text/xml"
    "text/x-ini" "application/x-desktop" "text/x-systemd-unit"
  ];
  archives = [
    "application/zip" "application/x-tar" "application/x-compressed-tar"
    "application/x-xz-compressed-tar" "application/x-bzip2-compressed-tar"
    "application/x-zstd-compressed-tar" "application/gzip" "application/x-7z-compressed"
    "application/x-rar" "application/vnd.rar"
  ];
  web = [
    "text/html" "application/xhtml+xml" "x-scheme-handler/http" "x-scheme-handler/https"
  ];
in
{
  # Images: Loupe (GNOME's image viewer). Arrows go through the folder.
  home.packages = [ pkgs.loupe ];

  # PDFs (and ebooks): Zathura, keyboard-driven, vim keys. Colors come from
  # the theme (home/theme.nix); Ctrl+R recolors the page too.
  programs.zathura = {
    enable = true;
    options = {
      selection-clipboard = "clipboard"; # selecting text copies it (Ctrl+V pastes)
      guioptions = "s"; # just the status bar
      recolor-keephue = true; # recolored pages keep their colors' hues
    };
  };

  # Video and music: mpv, with uosc (a modern control bar and menus) and
  # thumbfast (thumbnails above the bar while seeking).
  programs.mpv = {
    enable = true;
    scripts = with pkgs.mpvScripts; [ uosc thumbfast ];
    config = {
      osc = "no"; # mpv's own controls off: uosc draws them
      osd-bar = "no";
      border = "no"; # uosc has its own title bar
      keep-open = "yes"; # stay at the end instead of closing
    };
  };

  # Text files open in Neovim in a foot window. Neovim's own entry
  # (nvim.desktop) wants a terminal around it, which only some apps know
  # how to start; this one, with the same name in ~/.local/share/
  # applications, takes its place (files there win over the system's).
  xdg.dataFile."applications/nvim.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Neovim
    GenericName=Text Editor
    Comment=Edit text files in Neovim
    Exec=foot nvim %F
    Icon=nvim
    Terminal=false
    Categories=Utility;TextEditor;
    MimeType=${lib.concatStringsSep ";" text};
  '';

  # Which app opens what: ~/.config/mimeapps.list, the table every app asks
  # (xdg-open, Nautilus, browsers, our drives popup). Written by Nix
  # (decided): "Always use" in an app's Open With can't change it; change
  # it here. Email (mailto:) links: later (NOTES.md).
  xdg.mimeApps = {
    enable = true;
    defaultApplications =
      open "org.gnome.Nautilus.desktop" [ "inode/directory" ]
      // open "org.pwmt.zathura-pdf-mupdf.desktop" [ "application/pdf" "application/epub+zip" "application/oxps" ]
      // open "org.gnome.Loupe.desktop" images
      // open "mpv.desktop" (video ++ audio)
      // open "nvim.desktop" text
      // open "org.gnome.FileRoller.desktop" archives
      // open "zen-beta.desktop" web;
  };
}
