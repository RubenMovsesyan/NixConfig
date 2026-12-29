# Gaming. On for every machine (low-end games on a laptop too); a machine can
# switch the group, or single parts, off in flake.nix:
#   mkHost "somebox" [ { my.gaming.lutris = false; } ]
{ config, lib, pkgs, ... }:

let
  cfg = config.my.gaming;

  # A yes/no option that defaults to on. Used for each part of the group.
  part = description: lib.mkOption {
    type = lib.types.bool;
    default = true;
    inherit description;
  };
in
{
  options.my.gaming = {
    enable = part "Gaming group (master switch).";
    steam = part "Steam, with Proton-GE added.";
    heroic = part "Heroic: Epic, GOG and Amazon games.";
    lutris = part "Lutris: everything else.";
    prismlauncher = part "Prism Launcher: Minecraft (instances, mod packs, several accounts).";
    performanceTools = part "MangoHud, gamemode and gamescope.";
  };

  # lib.mkMerge combines several blocks of settings; each lib.mkIf block only
  # applies when its condition is true.
  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      # 32-bit graphics libraries: most games (and Steam itself) need them.
      hardware.graphics.enable32Bit = true;
    }

    (lib.mkIf cfg.steam {
      programs.steam = {
        enable = true;
        # Proton-GE: Valve's Proton plus extra fixes; pick it per game in Steam.
        extraCompatPackages = [ pkgs.proton-ge-bin ];
      };
    })

    (lib.mkIf cfg.heroic { environment.systemPackages = [ pkgs.heroic ]; })
    (lib.mkIf cfg.lutris { environment.systemPackages = [ pkgs.lutris ]; })
    # nixpkgs' package brings the Java versions Minecraft needs, for Prism
    # alone (no Java on everyone's PATH).
    (lib.mkIf cfg.prismlauncher {
      environment.systemPackages = [ pkgs.prismlauncher ];
      # Minecraft LAN worlds: others on the network join over TCP. "Open to
      # LAN" picks a random port unless you type one, so set 25565 there
      # (Minecraft's usual port) and this lets it through the firewall.
      networking.firewall.allowedTCPPorts = [ 25565 ];
    })

    (lib.mkIf cfg.performanceTools {
      # Performance boost while a game runs: `gamemoderun %command%` in Steam.
      programs.gamemode.enable = true;
      users.users.${config.my.user.name}.extraGroups = [ "gamemode" ];
      # Gaming compositor (scaling, frame pacing): `gamescope -- %command%`.
      programs.gamescope.enable = true;
      # FPS / temperature overlay: `mangohud %command%`.
      environment.systemPackages = [ pkgs.mangohud ];
    })
  ]);
}
