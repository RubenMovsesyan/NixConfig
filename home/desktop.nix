# Desktop session: Hyprland config and the programs it starts. Hyprland's
# config (home/config/hypr) is linked live: edit, save, and Hyprland reloads
# it by itself.
{ lib, pkgs, live, ... }:

let
  # Link every file and folder in home/config/<dir> one by one, instead of
  # the whole folder, so other files can be added next to them (the theme
  # adds hypr/current_theme.lua, for example).
  linkEach = dir: lib.mapAttrs'
    (name: _: lib.nameValuePair "${dir}/${name}" { source = live "config/${dir}/${name}"; })
    (builtins.readDir ./config/${dir});
in
{
  # `//` merges attribute sets (the right side wins on duplicates).
  xdg.configFile = linkEach "hypr" // linkEach "elephant" // {
    # Quickshell (the bar, widgets): the whole folder, so new files appear
    # without a rebuild. Quickshell reloads on save.
    "quickshell".source = live "config/quickshell";
  };

  # Editor support for QML: Quickshell fills ~/.config/quickshell/.qmlls.ini
  # (where its modules are) for the QML language server, but only if the file
  # exists. It lands in the repo through the live link; .gitignore skips it.
  # home.activation: commands run on every switch; entryAfter orders them.
  home.activation.quickshellQmlls = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    # Quickshell turns the file into a link into /run/user/<uid>/, which
    # only exists while I'm logged in: at boot the link dangles, `-e` says
    # it's missing, and touch fails through it. So: missing = neither a
    # file nor a link (-L). A failing command here would stop the whole
    # activation, and every step after it.
    qmlls_ini="$HOME/.config/quickshell/.qmlls.ini"
    if [ -d "$HOME/.config/quickshell/" ] && [ ! -e "$qmlls_ini" ] && [ ! -L "$qmlls_ini" ]; then
      run touch "$qmlls_ini"
    fi
  '';

  # The "Fingerprints" launcher entry isn't here: Quickshell writes it at
  # login only on machines with a reader (quickshell/fingerprint/). The
  # folder must exist before elephant (walker's indexer) starts: it only
  # watches folders that were there when it started.
  # Nautilus: folders as a grid of icons and thumbnails (Ctrl+1 / Ctrl+2
  # switch per folder). dconf is GNOME's settings store; Home Manager writes
  # these keys at every switch, so a change made in Nautilus' own settings
  # lasts until the next switch.
  dconf.settings."org/gnome/nautilus/preferences".default-folder-viewer = "icon-view";
  # Sidebar bookmarks (decided 2026-12-17): Nix would write the list once,
  # when there is none, and Nautilus can change it after that. None yet:
  # the home folder's layout is still open (NOTES.md).

  # Launcher entries we don't want in Walker. A .desktop file in
  # ~/.local/share/applications with the same name as a package's wins over
  # it, and noDisplay (NoDisplay=true) keeps it out of menus; the programs
  # themselves still work from a terminal. foot's client/server entries are
  # for running foot as a daemon, which we don't; btop is a terminal tool.
  xdg.desktopEntries.btop = { name = "btop++"; noDisplay = true; };
  xdg.desktopEntries.footclient = { name = "Foot Client"; noDisplay = true; };
  xdg.desktopEntries.foot-server = { name = "Foot Server"; noDisplay = true; };

  # "Displays" in the launcher: resolution, scale, orientation and the
  # arrangement of the monitors (quickshell/display/DisplaySettings.qml).
  xdg.desktopEntries.displays = {
    name = "Displays";
    comment = "Monitors: resolution, scale, orientation, arrangement";
    exec = "qs ipc call display settings";
    icon = "video-display";
    categories = [ "Settings" ];
  };

  # "Drives" in the launcher: opens the drives popup (Super+Ctrl+D too).
  # Home Manager writes it as ~/.local/share/applications/drives.desktop.
  xdg.desktopEntries.drives = {
    name = "Drives";
    comment = "USB drives and SD cards: mount, open, eject";
    exec = "qs ipc call drives toggle";
    icon = "drive-removable-media";
    categories = [ "System" ];
  };

  # Text or a QR code from the screen, in the launcher.
  xdg.desktopEntries.screen-text = {
    name = "Text from screen";
    comment = "Copy the text or QR code in an area of the screen";
    exec = "screen-text";
    icon = "edit-paste";
    categories = [ "Utility" ];
  };

  # The colour picker in the launcher.
  xdg.desktopEntries.colorpicker = {
    name = "Colour picker";
    comment = "Pick a colour on the screen; its hex code is copied";
    exec = "colorpicker";
    icon = "color-select";
    categories = [ "Graphics" ];
  };

  home.activation.userApplications = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run mkdir -p "$HOME/.local/share/applications"
  '';

  # Polkit agent (the password dialog when an app asks for admin rights):
  # Soteria, in modules/desktop/default.nix.

  # Started by Hyprland itself (home/config/hypr/autostart.lua) or by key
  # bindings. Quickshell may replace several of these later.
  home.packages = with pkgs; [
    quickshell # the bar and widgets (qs), home/config/quickshell
    # notifications: Quickshell itself (quickshell/notifications/)
    libnotify # notify-send, to send one
    sound-theme-freedesktop # notification sounds (picked in the audio panel)
    walker # launcher and menus
    elephant # walker's backend; also records clipboard history
    wtype # types text into windows (walker's emoji/symbol "type")
    libqalculate # qalc, for walker's calculator
    # screenshots: home/bin/screenshot + quickshell/capture/
    grim # takes the picture
    slurp # selects a region or a window
    wayfreeze # freezes the screen while selecting
    satty # draws on a screenshot (arrows, boxes, text, blur)
    hyprpicker # colour picker (home/bin/colorpicker, Super+Ctrl+C)
    # Text and QR codes from the screen (home/bin/screen-text, Super+Ctrl+T)
    # and the Wi-Fi popup's Share code (home/bin/wifi-qr).
    # `.override { ... }` builds a package with different options: here
    # Tesseract with only the English language data (all of them: ~650 MB).
    (tesseract.override { enableLanguages = [ "eng" ]; })
    zbar # reads QR codes and barcodes (zbarimg)
    qrencode # makes QR codes
    glib # `gio trash`: Delete on a recording's thumbnail (to the trash)
    hyprsunset # night light
    wl-clipboard
    cliphist # clipboard history (unused for now: walker's clipboard does it)
    playerctl # media keys
    psmisc # killall (nightlight.sh)
    chromium # web apps (webapp-create)
    file # webapp-create checks downloaded icons
    # Wi-Fi TUI: nmtui, part of NetworkManager (run it in a terminal)
    # lock screen: hyprlock, from modules/desktop/default.nix
    # hypridle (locks before sleep): a NixOS service, see hypr/hypridle.conf
  ];

  # Terminal: foot. Its font and colours come from the theme (Stylix).
  # All options: `man foot.ini`.
  programs.foot = {
    enable = true;
    settings = {
      main.pad = "8x8";
      mouse.hide-when-typing = "yes";
      # The clipboard keys every other app has, which Super+C / Super+V and
      # the clipboard history send (home/config/hypr/bindings/clipboard.lua):
      # Ctrl+Insert copies, Shift+Insert pastes the clipboard. foot's own
      # Shift+Insert pasted the selection instead (it's still on the middle
      # mouse button).
      key-bindings = {
        clipboard-copy = "Control+Shift+c XF86Copy Control+Insert";
        clipboard-paste = "Control+Shift+v XF86Paste Shift+Insert";
        primary-paste = "none";
      };
    };
  };

  # Apps that ask to stay awake (a video playing, a game running) ask over
  # D-Bus; this service turns each request into a logind "idle" inhibitor,
  # which the bar's idle timers respect (home/screensaver-bridge.py).
  # writers.writePython3Bin makes a program from a Python file, with the
  # libraries it needs (dbus-next: talks D-Bus) on its own path only, and
  # checks the file with flake8 when it builds; E501: long lines are fine.
  systemd.user.services.screensaver-bridge = {
    Unit = {
      Description = "Stay-awake requests from apps (org.freedesktop.ScreenSaver)";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.writers.writePython3Bin "screensaver-bridge" {
        libraries = [ pkgs.python3Packages.dbus-next ];
        flakeIgnore = [ "E501" ];
      } ./screensaver-bridge.py}/bin/screensaver-bridge";
      # systemd-inhibit, and the `sleep` it runs while holding an inhibitor
      Environment = "PATH=${lib.makeBinPath [ pkgs.systemd pkgs.coreutils ]}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # The mouse cursor comes from the theme too (themes/defaults.nix): Stylix
  # sets it for Hyprland, GTK and X11 apps.
}
