# Everyday graphical apps. (Zen browser comes from its own flake:
# modules/packages/flake-packages.nix.)
{ lib, pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Official client; alternatives (Vesktop, native client): later.
    # Workaround (2026-12-28, Discord 1.0.171): the package ships its modules
    # as modules/<name>/, but this Discord only finds them through the new
    # updater (modules/<name>-<version>/) or build_info.json's
    # localModulesRoot. Without that it fails at start with "Cannot find
    # module 'discord_desktop_core'". Pointing localModulesRoot at the bundled
    # modules fixes it. Drop this once nixpkgs fixes the package.
    (discord.override {
      unwrappedDiscord = discord.unwrappedDiscord.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          bi=$out/opt/Discord/resources/build_info.json
          ${lib.getExe jq} --arg m "$out/opt/Discord/modules" \
            '. + {localModulesRoot: $m}' "$bi" > build_info.tmp
          install -m444 build_info.tmp "$bi"
        '';
      });
    })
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
