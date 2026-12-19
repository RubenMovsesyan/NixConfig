# Hyprland's look (gaps, border, rounding, window animations) and the lock
# screen's colours and font, from the theme.
{ config, lib, osConfig, pkgs, ... }:

let
  look = osConfig.my.themeSettings.look;
  palette = config.my.palette;

  # A colour from the theme file: a slot name ("base0D") or a hex code.
  # lib.removePrefix "#" "#c9900f" = "c9900f".
  hex = c: lib.removePrefix "#" (palette.${c} or c);

  # The border gradient: the first colour solid (ff), the rest slightly
  # see-through (ee), as Lua strings "rgba(c9900fff)".
  # lib.imap0 is map with the position (0, 1, ...) as well.
  borderColors = lib.concatStringsSep ", " (lib.imap0
    (i: c: ''"rgba(${hex c}${if i == 0 then "ff" else "ee"})"'')
    look.border.colors);

  # Window animation styles a theme can pick (look.animations). Layers
  # (bar popups, Walker) never animate: hypr/lookandfeel.lua turns them off.
  animationStyles = {
    snappy = ''
      hl.config({ animations = { enabled = true } })
      hl.curve("snappy", { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })
      hl.animation({ leaf = "workspaces", enabled = false })
      hl.animation({ leaf = "windows",    enabled = true, speed = 2, bezier = "snappy", style = "popin 87%" })
      hl.animation({ leaf = "fadeIn",     enabled = true, speed = 2, bezier = "snappy" })
      hl.animation({ leaf = "fadeOut",    enabled = true, speed = 2, bezier = "snappy" })
    '';
    none = ''
      hl.config({ animations = { enabled = false } })
    '';
  };
in
{
  # Loaded by home/config/hypr/lookandfeel.lua.
  xdg.configFile."hypr/current_theme.lua".text = ''
    -- Generated from the theme by home/theming/hyprland.nix.
    hl.config({
        general = {
            gaps_in     = ${toString look.gaps.inner},
            gaps_out    = ${toString look.gaps.outer},
            border_size = ${toString look.border.width},
            col = {
                active_border = { colors = { ${borderColors} }, angle = ${toString look.border.angle} },
            },
        },
        decoration = {
            rounding = ${toString look.rounding},
        },
    })
    -- What shows for a moment at startup, before anything draws: the
    -- blurred wallpaper's average colour (a file made at build time,
    -- modules/desktop/startup.nix), so it's close to the picture.
    local bg = io.open("${osConfig.my.wallpaperBlurredColor}", "r")
    if bg then
        hl.config({ misc = { background_color = "rgb(" .. bg:read("l") .. ")" } })
        bg:close()
    end
    -- The blurred wallpaper, the first thing on screen at startup
    -- (hypr/autostart.lua), as on the boot splash.
    startup_wallpaper = "${pkgs.swaybg}/bin/swaybg --image ${osConfig.my.wallpaperBlurred} --mode fill"
  '' + animationStyles.${look.animations};

  # The colours and font for the lock screen (home/config/hypr/hyprlock.conf
  # sources this), as hyprlang variables: `$accent = rgb(c9900f)`.
  # In a Nix string `$${` is a literal "${", so a "$" right before an
  # interpolation is written `\$`.
  # lib.mapAttrsToList turns { name = value; } into a list, one per entry.
  xdg.configFile."hypr/hyprlock-theme.conf".text = lib.concatStringsSep "\n" (
    [ "$font = ${config.stylix.fonts.monospace.name}"
      # The blurred wallpaper (modules/desktop/startup.nix), as on the
      # boot menu, the splash and the login screen.
      "$wallpaperBlurred = ${osConfig.my.wallpaperBlurred}" ]
    ++ lib.mapAttrsToList (name: c: "\$${name} = rgb(${hex c})") palette
  ) + "\n";
}
