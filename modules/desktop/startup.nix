# Startup: from power-on to the desktop in one look, the theme's wallpaper
# blurred (NOTES.md, "Startup experience").
#
#   Limine         the boot menu, 2 s, on the blurred wallpaper
#   Plymouth       the boot splash: blurred wallpaper + loading lines
#                  (home/config/quickshell/startup/lines.txt), instead of
#                  scrolling boot text
#   greetd         the login screen: Hyprland running a small Quickshell
#                  greeter (./greeter/) that looks like the lock screen
#   after login    Hyprland starts the desktop; Quickshell covers it with the
#                  blurred wallpaper and the same lines, then fades to the
#                  desktop (home/config/quickshell/startup/)
#
# The lock screen (hyprlock) uses the same blurred picture: my.wallpaperBlurred.
{ config, lib, pkgs, ... }:

let
  theme = config.my.themeSettings;
  c = theme.colors;
  font = config.stylix.fonts.monospace;

  # The wallpaper, blurred and a little darker, made at build time: a new
  # theme makes a new one. ImageMagick: shrink it (a blur doesn't need the
  # detail, and Limine and Plymouth load it at boot), blur, darken to 60% (light text stays readable on it).
  # runCommand runs a shell script whose result is the file $out.
  blurred = ext: pkgs.runCommand "wallpaper-blurred.${ext}"
    { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick ${theme.wallpaper} -resize '1600x1600>' -blur 0x18 -modulate 60 ${ext}:$out
  '';

  # The loading lines: lib.splitString cuts the file into lines;
  # lib.filter keeps the ones that aren't empty or comments.
  lines = lib.filter (l: l != "" && !lib.hasPrefix "#" l)
    (lib.splitString "\n" (builtins.readFile ../../home/config/quickshell/startup/lines.txt));

  # "c8b07a" -> 0.78...: Plymouth wants colours as three numbers from 0 to 1.
  # lib.fromHexString reads hex; builtins.substring start length string.
  channel = hex: i: toString ((lib.fromHexString (builtins.substring i 2 hex)) / 255.0);
  rgb = hex: "${channel hex 0}, ${channel hex 2}, ${channel hex 4}";

  # ---- Plymouth theme ----
  # A "script" theme: Plymouth runs nixconfig.script (its own small
  # language) at ~50 frames a second. It covers the screen with the picture
  # and fades the lines in and out, a new one every 3 s, starting at a
  # random one. If the boot asks for a password (disk encryption, later),
  # it shows the prompt and dots for the typed characters.
  plymouthTheme = pkgs.runCommand "plymouth-theme-nixconfig" { } ''
    dir=$out/share/plymouth/themes/nixconfig
    mkdir -p $dir
    cp ${blurred "png"} $dir/background.png
    cat > $dir/nixconfig.plymouth <<EOF
    [Plymouth Theme]
    Name=NixConfig
    Description=The blurred wallpaper and loading lines
    ModuleName=script

    [script]
    ImageDir=$dir
    ScriptFile=$dir/nixconfig.script
    EOF
    cp ${pkgs.writeText "nixconfig.script" plymouthScript} $dir/nixconfig.script
  '';
  plymouthScript = ''
    W = Window.GetWidth(); H = Window.GetHeight();

    # The picture, scaled to cover the whole screen, centred.
    bg = Image("background.png");
    f = Math.Max(W / bg.GetWidth(), H / bg.GetHeight());
    bg = bg.Scale(bg.GetWidth() * f, bg.GetHeight() * f);
    bgSprite = Sprite(bg);
    bgSprite.SetPosition((W - bg.GetWidth()) / 2, (H - bg.GetHeight()) / 2, -10);

    ${lib.concatStringsSep "\n" (lib.imap0 (i: l: "lines[${toString i}] = \"${lib.escape [ "\"" "\\" ] l}\";") lines)}
    count = ${toString (builtins.length lines)};
    font = "${font.name} 18";

    line = Math.Int(Math.Random() * count);
    textSprite = Sprite();
    frame = 0;
    fun show() {
      textSprite.SetImage(Image.Text(lines[line], ${rgb c.base05}, 1, font));
      textSprite.SetPosition((W - textSprite.GetImage().GetWidth()) / 2, H * 0.62, 10);
    }
    show();

    # 150 frames = 3 s per line: fade in for 20, hold, fade out for 20.
    fun refresh() {
      frame = frame + 1;
      if (frame >= 150) {
        frame = 0;
        line = line + 1;
        if (line >= count) line = 0;
        show();
      }
      if (frame < 20) o = frame / 20;
      else if (frame > 130) o = (150 - frame) / 20;
      else o = 1;
      textSprite.SetOpacity(o);
    }
    Plymouth.SetRefreshFunction(refresh);

    # ---- A password prompt, if the boot asks for one ----
    promptSprite = Sprite(); dotsSprite = Sprite();
    fun password(prompt, bullets) {
      promptSprite.SetImage(Image.Text(prompt, ${rgb c.base05}, 1, font));
      promptSprite.SetPosition((W - promptSprite.GetImage().GetWidth()) / 2, H * 0.45, 10);
      dots = ""; i = 0;
      while (i < bullets) { dots = dots + "•"; i = i + 1; }
      dotsSprite.SetImage(Image.Text(dots + " ", ${rgb c.base0D}, 1, font));
      dotsSprite.SetPosition((W - dotsSprite.GetImage().GetWidth()) / 2, H * 0.5, 10);
      promptSprite.SetOpacity(1); dotsSprite.SetOpacity(1);
    }
    fun normal() { promptSprite.SetOpacity(0); dotsSprite.SetOpacity(0); }
    Plymouth.SetDisplayPasswordFunction(password);
    Plymouth.SetDisplayNormalFunction(normal);
  '';

  # The theme's monospace font as one file, for the splash's text (Plymouth
  # has no font directory in the initrd: boot.plymouth.font is one file).
  fontFile = pkgs.runCommand "plymouth-font.ttf" { } ''
    cp "$(find ${font.package} -name '*-Regular.ttf' | sort | head -1)" $out
  '';

  # ---- Greeter ----
  user = config.my.user.name;
  # What the greeter starts after a good password (through `session` below).
  startDesktop = pkgs.writeShellScript "start-desktop" ''
    # Tell systemd's user services which login session this is (the polkit
    # agent, Soteria, needs it to register for this session).
    systemctl --user import-environment XDG_SESSION_ID
    exec start-hyprland
  '';
  # What greetd runs: the login shell, so ~/.zprofile etc. are read, then
  # start-desktop; all output to the journal (journalctl -t desktop).
  session = pkgs.writeShellScript "desktop-session" ''
    exec ${pkgs.systemd}/bin/systemd-cat --identifier=desktop \
      ${pkgs.zsh}/bin/zsh -l -c 'exec ${startDesktop}'
  '';
  # The greeter's Quickshell config: the QML in ./greeter/ plus what Nix
  # knows (who logs in, colours, font, the picture, the session command).
  greeterConfig = pkgs.runCommand "greeter-quickshell" { } ''
    mkdir -p $out
    cp ${./greeter/shell.qml} $out/shell.qml
    cp ${pkgs.writeText "config.json" (builtins.toJSON {
      inherit user;
      name = if config.my.user.fullName != null then config.my.user.fullName else user;
      # One program, no arguments: greetd joins the list into one shell
      # command line, so arguments with spaces would be split.
      command = [ "${session}" ];
      wallpaper = "${blurred "jpg"}";
      font = font.name;
      colors = {
        background = "#${c.base00}"; surface = "#${c.base01}"; foreground = "#${c.base05}";
        accent = "#${c.base0D}"; red = "#${c.base08}"; warm = "#${c.base0A}";
      };
    })} $out/config.json
  '';
  # The greeter's Hyprland: no logo, no animations, keyboard like the
  # session's (home/config/hypr/input.lua). It runs the greeter and exits
  # when the greeter does (after handing greetd the session, or a crash):
  # greetd then starts the session, or a new greeter.
  greeterHyprland = pkgs.writeText "greeter-hyprland.lua" ''
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
    hl.config({
      input = { kb_layout = "us" },
      misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        background_color = "rgb(${c.base00})",
        force_default_wallpaper = 0,
        disable_watchdog_warning = true,
      },
      animations = { enabled = false },
      cursor = { inactive_timeout = 3, hide_on_key_press = true },
    })
    hl.on("hyprland.start", function()
      hl.exec_cmd("${pkgs.quickshell}/bin/qs -p ${greeterConfig}; ${config.programs.hyprland.package}/bin/hyprctl dispatch 'hl.dsp.exit()'")
    end)
  '';
  greeter = pkgs.writeShellScript "greeter" ''
    # The greeter user has no home: caches and state go in its runtime dir.
    export XDG_CACHE_HOME=$XDG_RUNTIME_DIR/cache XDG_STATE_HOME=$XDG_RUNTIME_DIR/state XDG_DATA_HOME=$XDG_RUNTIME_DIR/data
    # Hyprland itself, not start-hyprland (its crash recovery ignores
    # --config). Output to the journal (journalctl -t greeter).
    exec ${pkgs.systemd}/bin/systemd-cat --identifier=greeter \
      ${config.programs.hyprland.package}/bin/Hyprland --config ${greeterHyprland}
  '';
in
{
  options.my.wallpaperBlurred = lib.mkOption {
    type = lib.types.path;
    readOnly = true;
    internal = true;
    description = "The theme's wallpaper, blurred (Limine, splash, greeter, lock screen).";
  };

  config = {
    my.wallpaperBlurred = blurred "jpg";

    # ---- Limine ----
    # Stylix sets the plain wallpaper; mkForce replaces it.
    boot.loader.limine.style.wallpapers = lib.mkForce [ (blurred "jpg") ];
    boot.loader.timeout = 2;

    # ---- Quiet boot + splash ----
    boot.plymouth = {
      enable = true;
      theme = "nixconfig";
      themePackages = [ plymouthTheme ];
      font = "${fontFile}";
    };
    stylix.targets.plymouth.enable = false;    # our own theme instead
    # No boot text: the kernel and systemd only print errors. "splash"
    # tells Plymouth to draw.
    boot.consoleLogLevel = 3;
    boot.kernelParams = [ "quiet" "splash" "loglevel=3" "rd.udev.log_level=3" "udev.log_priority=3"
      "rd.systemd.show_status=auto" "systemd.show_status=auto" ];

    # ---- Login: greetd + the greeter ----
    services.greetd = {
      enable = true;
      settings.default_session = {
        command = "${greeter}";
        user = "greeter";
      };
    };
    # The login password unlocks the keyring (as the console login did);
    # a fingerprint can't, so the greeter asks for the password.
    security.pam.services.greetd.enableGnomeKeyring = true;
    security.pam.services.greetd.fprintAuth = false;
  };
}
