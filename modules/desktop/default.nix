# The desktop: Hyprland + Quickshell, started by the login screen (greetd,
# see startup.nix). The desktop's own config files are in home/desktop.nix.
{ lib, pkgs, ... }:

{
  imports = [
    ./audio.nix
    ./fonts.nix
    ./theme.nix # Stylix + themes/
    ./apps.nix
    ./startup.nix # boot menu, splash, login screen
  ];

  # Hyprland, plus what it needs from the system: its portal (screen sharing,
  # file pickers), polkit, session files.
  programs.hyprland.enable = true;

  # GTK file picker etc. for apps that ask the portal for one.
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  # Lock screen (hyprlock needs a PAM entry to check the password). This
  # also turns on hypridle as a systemd user service, which we use only to
  # lock before sleep (home/config/hypr/hypridle.conf).
  programs.hyprlock.enable = true;
  # hyprlock reads the fingerprint reader itself, at the same time as the
  # password field. Its PAM entry must check the password only: with
  # fprintd on, NixOS adds the fingerprint to every PAM entry by default,
  # and then typing a password would wait for the reader first.
  security.pam.services.hyprlock.fprintAuth = false;

  # Polkit agent: the password dialog when an app asks for admin rights
  # (enrolling a fingerprint, mounting a disk, ...). Soteria, a small GTK
  # one, run as a systemd user service. hyprpolkitagent 0.2.0 crashed
  # whenever it opened its dialog (in its toolkit, hyprtoolkit).
  security.soteria.enable = true;
  # Tied to the desktop session: stopped with it (partOf), and never the
  # one to start it (the module's `wants` removed; mkForce replaces the
  # module's value instead of adding to it). Without this, at logout it
  # crashed with Hyprland, its restart switched the session target back on
  # with no desktop running, which started hypridle with no Hyprland
  # (it gave up: no locking), and itself in the ended session (no password
  # prompts) after logging back in.
  systemd.user.services.polkit-soteria = {
    partOf = [ "graphical-session.target" ];
    wants = lib.mkForce [ ];
  };

  # Keyring: where apps keep their passwords and logins (browsers, VS Code,
  # git credential helpers, ...). Apps ask for them over D-Bus (the "Secret
  # Service" API); gnome-keyring answers and keeps them in an encrypted file
  # in ~/.local/share/keyrings, encrypted with the login password.
  services.gnome.gnome-keyring.enable = true;
  # PAM (the steps every login runs) hands the password typed at login to
  # the keyring, which unlocks it: no second prompt. The login screen is
  # greetd (its PAM settings: startup.nix); `login` is the text console
  # login (Ctrl+Alt+F2...), kept as a fallback. A fingerprint can't unlock
  # the keyring (no password to hand over): then the first app that needs
  # it asks once.
  security.pam.services.login.enableGnomeKeyring = true;
  # So the console login asks for the password, not a finger (a fingerprint
  # would leave the keyring locked). The lock screen, sudo and polkit
  # prompts still take a finger.
  security.pam.services.login.fprintAuth = false;
  # "Passwords and Keys": see and delete what apps saved.
  programs.seahorse.enable = true;
  # No SSH agent: the SSH key has no passphrase (decided 2026-12-16).

  # Removable drives. udisks2 (on by default in NixOS, written here to say
  # so) mounts them without root: polkit lets the user at the screen mount
  # removable drives. Nothing mounts by itself: the bar's drive icon does it
  # (home/config/quickshell/drives/).
  services.udisks2.enable = true;
  # gvfs: the trash for apps and file managers, and drives / phones /
  # network shares in a file manager's sidebar.
  services.gvfs.enable = true;

  # Tell Electron/Chromium apps (Discord, ...) to use Wayland directly.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # The compose key (Caps Lock, home/compose.nix) in GTK apps (Zen,
  # Nautilus, ...): GTK's own compose handling, which reads ~/.XCompose.
  # By default GTK hands typing to the compositor's input-method protocol,
  # and with no input method running (we have none) Compose then does
  # nothing in GTK apps. Qt, foot and Chromium/Electron read ~/.XCompose
  # themselves and need nothing. Remove this if an input method (fcitx5,
  # e.g. for Chinese or Japanese typing) is ever added.
  # sessionVariables (not Hyprland's env): every login gets them, and so
  # does systemd's user manager, so apps started by Walker (through a
  # user service) get it too.
  environment.sessionVariables.GTK_IM_MODULE = "simple";
}
