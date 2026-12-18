# Everyday graphical apps. (Zen browser comes from its own flake:
# modules/packages/flake-packages.nix.)
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    discord # official client; alternatives (Vesktop, native client): later
    spotify
    localsend # share files with phones/other machines (has a window rule)

    # File manager: Nautilus (GNOME Files), Super+Shift+F. Drives, phones and
    # the trash come from gvfs (modules/desktop/default.nix).
    nautilus
    file-roller # archives: open .zip/.tar/.7z as folders; Nautilus can
    #             already compress and extract by itself
    ffmpegthumbnailer # thumbnails of videos (images it does itself; PDFs
    #                   come with the PDF viewer, step 4 in NOTES.md)
  ];

  # Screen recording (home/bin/record): the graphics card encodes the video.
  # The module also installs a small helper with the right to read the
  # screen directly (gsr-kms-server, a "security wrapper" in
  # /run/wrappers/bin), which some ways of capturing need.
  programs.gpu-screen-recorder.enable = true;

  # Right-click > "Open in foot": a small Nautilus extension. This NixOS
  # module installs it and tells Nautilus where its extensions are.
  programs.nautilus-open-any-terminal = {
    enable = true;
    terminal = "foot";
  };

  # LocalSend needs its port open to receive files.
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];
}
