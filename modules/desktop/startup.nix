# Startup: from power-on to the desktop in one look, the theme's wallpaper
# blurred (NOTES.md, "Startup experience").
#
#   Limine         the boot menu, 2 s, on the blurred wallpaper
#   Plymouth       the boot splash: blurred wallpaper + loading lines
#                  (home/config/quickshell/startup/lines.txt), instead of
#                  scrolling boot text
#   greetd         at boot: starts the user's desktop straight away (no
#                  second compositor, so no black gap), and Quickshell locks
#                  it at once with the login screen; the password unlocks it
#                  (and the keyring) and it fades to the desktop
#                  (home/config/quickshell/startup/StartupCover.qml)
#   after logout   greetd's login screen: Hyprland running a small Quickshell
#                  greeter (./greeter/) that looks the same; after login a
#                  cover with the loading lines fades to the desktop
#
# Seamless: Plymouth stops drawing but leaves its last picture on screen
# ("deactivate") when greetd starts; Hyprland takes the screen over from
# there and starts swaybg with the blurred picture first thing; Plymouth
# quits ("--retain-splash": without clearing the screen) a few seconds
# later.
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

  # Its average colour, "rrggbb", in a file: what Hyprland shows for the
  # moment before anything draws (read by the Lua config when Hyprland
  # starts, so nothing here has to read a built file). %[hex:...] gives
  # RRGGBB plus maybe alpha; cut keeps 6 characters.
  blurredColor = pkgs.runCommand "wallpaper-blurred-color" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick ${blurred "png"} -resize '1x1!' -format '%[hex:p{0,0}]' info: | cut -c1-6 > $out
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

  # ---- Which graphics card draws (read by both Hyprlands below) ----
  # Hyprland draws with the first card in AQ_DRM_DEVICES, or else card0,
  # whichever that is. On a desktop with an NVIDIA card and a CPU with its
  # own graphics, card0 can be the CPU's chip while the screens are on the
  # NVIDIA card: everything (games too) would be drawn by the small chip
  # and copied over. So, at login: the cards with a screen connected first,
  # then the others (a screen plugged in there later still works). On a
  # laptop that puts the built-in screen's chip first, as it should be.
  # If the first card is NVIDIA, its settings for video decoding and GL
  # (as Hyprland's NVIDIA page advises), which would be wrong on a laptop
  # where NVIDIA only helps out. Sourced (`.`) so the exports stay.
  gpuEnv = pkgs.writeText "gpu-env.sh" ''
    first=""; rest=""; n=0
    for card in /sys/class/drm/card[0-9]*; do
      case $card in *-*) continue ;; esac     # card1-DP-3: a connector
      n=$((n + 1))
      dev=/dev/dri/''${card##*/}
      if cat "$card"-*/status 2>/dev/null | grep -qx connected; then
        first=$first''${first:+:}$dev
      else
        rest=$rest''${rest:+:}$dev
      fi
    done
    if [ "$n" -gt 1 ] && [ -n "$first" ]; then
      export AQ_DRM_DEVICES=$first''${rest:+:$rest}
      main=''${first%%:*}                     # /dev/dri/card1
      if [ "$(cat /sys/class/drm/''${main##*/}/device/vendor)" = 0x10de ]; then
        export LIBVA_DRIVER_NAME=nvidia NVD_BACKEND=direct __GLX_VENDOR_LIBRARY_NAME=nvidia
      fi
    elif [ "$n" = 1 ] && [ -e /proc/driver/nvidia/version ]; then
      export LIBVA_DRIVER_NAME=nvidia NVD_BACKEND=direct __GLX_VENDOR_LIBRARY_NAME=nvidia
    fi
  '';

  # ---- Greeter ----
  user = config.my.user.name;
  # What the greeter starts after a good password (through `session` below).
  startDesktop = pkgs.writeShellScript "start-desktop" ''
    # Tell systemd's user services which login session this is (the polkit
    # agent, Soteria, needs it to register for this session).
    systemctl --user import-environment XDG_SESSION_ID
    # Which graphics card draws (gpuEnv above); services get the NVIDIA
    # settings too.
    . ${gpuEnv}
    systemctl --user import-environment AQ_DRM_DEVICES LIBVA_DRIVER_NAME NVD_BACKEND __GLX_VENDOR_LIBRARY_NAME 2> /dev/null || true
    # The keyring daemon PAM started at login: finish starting it (as GNOME
    # does). Without this a daemon started without a password (the boot
    # login) can't unlock or create the login keyring when the lock screen
    # hands it the password. It prints settings for the shell: not needed.
    ${pkgs.gnome-keyring}/bin/gnome-keyring-daemon --start --components=pkcs11,secrets > /dev/null
    exec start-hyprland
  '';
  # What greetd runs: the login shell, so ~/.zprofile etc. are read, then
  # start-desktop; all output to the journal (journalctl -t desktop).
  session = pkgs.writeShellScript "desktop-session" ''
    exec ${pkgs.systemd}/bin/systemd-cat --identifier=desktop \
      ${pkgs.zsh}/bin/zsh -l -c 'exec ${startDesktop}'
  '';
  # The same, at boot without a password: DESKTOP_STARTUP_LOCK tells
  # Quickshell (and Hyprland's autostart, in case Quickshell fails) to lock
  # the desktop before anything else.
  bootSession = pkgs.writeShellScript "desktop-session-locked" ''
    export DESKTOP_STARTUP_LOCK=1
    exec ${session}
  '';
  plymouth = "${config.boot.plymouth.package}/bin/plymouth";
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
        background_color = "rgb(${c.base00})",  -- replaced below
        force_default_wallpaper = 0,
        disable_watchdog_warning = true,
      },
      animations = { enabled = false },
      cursor = { inactive_timeout = 3, hide_on_key_press = true },
    })
    local f = io.open("${blurredColor}", "r")
    if f then hl.config({ misc = { background_color = "rgb(" .. f:read("l") .. ")" } }); f:close() end
    hl.on("hyprland.start", function()
      hl.exec_cmd("${pkgs.quickshell}/bin/qs -p ${greeterConfig}; ${config.programs.hyprland.package}/bin/hyprctl dispatch 'hl.dsp.exit()'")
    end)
  '';
  greeter = pkgs.writeShellScript "greeter" ''
    # The greeter user has no home: caches and state go in its runtime dir.
    export XDG_CACHE_HOME=$XDG_RUNTIME_DIR/cache XDG_STATE_HOME=$XDG_RUNTIME_DIR/state XDG_DATA_HOME=$XDG_RUNTIME_DIR/data
    . ${gpuEnv}     # which graphics card draws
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
  options.my.wallpaperBlurredColor = lib.mkOption {
    type = lib.types.path;
    readOnly = true;
    internal = true;
    description = "A file with the blurred wallpaper's average colour (rrggbb), for Hyprland's background.";
  };

  config = {
    my.wallpaperBlurred = blurred "jpg";
    my.wallpaperBlurredColor = blurredColor;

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

    # ---- Login: greetd ----
    services.greetd = {
      enable = true;
      # Once, at boot: the desktop, locked at once by Quickshell. greetd
      # starts it without asking for a password; the lock asks instead.
      settings.initial_session = {
        command = "${bootSession}";
        inherit user;
      };
      # Every time after that (after logging out): the greeter.
      settings.default_session = {
        command = "${greeter}";
        user = "greeter";
      };
      # Don't wait for Plymouth to quit (that would clear the screen first):
      # the handover below.
      greeterManagesPlymouth = true;
      # greetd puts the screen's terminal in text mode before each session
      # (for text logins), which shows the empty console for a moment
      # between the splash and Hyprland. Ours are all graphical: graphics
      # mode, as other login managers do, so the splash's picture stays
      # until Hyprland draws. overrideAttrs changes how a package is built;
      # postPatch runs on the source before building, and substituteInPlace
      # --replace-fail fails the build if the line is no longer there.
      package = pkgs.greetd.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace greetd/src/session/worker.rs --replace-fail \
            'target_term.kd_setmode(terminal::KdMode::Text)?;' \
            'target_term.kd_setmode(terminal::KdMode::Graphics)?;'
        '';
      });
    };
    systemd.services.greetd.serviceConfig = {
      # Plymouth stops drawing and lets go of the screen, its picture still
      # showing; Hyprland takes over from there. "-": go on if it fails.
      ExecStartPre = [ "-${plymouth} deactivate" ];
      # Start right away ("idle", the default, waits for every other start
      # job, among them plymouth-quit below, which waits for greetd).
      Type = lib.mkForce "simple";
    };
    # Plymouth quits once Hyprland has the screen, leaving it as it is.
    # ExecStart = [ "" ... ]: the "" clears the unit's own command first.
    systemd.services.plymouth-quit = {
      after = [ "greetd.service" ];
      serviceConfig.ExecStartPre = "${pkgs.coreutils}/bin/sleep 5";
      serviceConfig.ExecStart = [ "" "-${plymouth} quit --retain-splash" ];
    };

    # The login password unlocks the keyring: at the greeter (greetd's PAM)
    # and at the boot lock (Quickshell's, PAM service "desktop-unlock"). A
    # fingerprint can't, so both ask for the password.
    security.pam.services.greetd.enableGnomeKeyring = true;
    security.pam.services.greetd.fprintAuth = false;
    security.pam.services.desktop-unlock = {
      enableGnomeKeyring = true;
      fprintAuth = false;
    };
  };
}
