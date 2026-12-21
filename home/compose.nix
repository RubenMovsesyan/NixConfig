# The compose key: Caps Lock (home/config/hypr/input.lua, compose:caps).
# Press and let go of Caps Lock, then type a short sequence:
#
#   Caps  space n    my full name
#   Caps  space e    my email (this machine's git email)
#   Caps  ' e        é      Caps  " u   ü      Caps  ~ n   ñ
#   Caps  ` a        à      Caps  ^ o   ô      Caps  , c   ç
#   ...and the rest of the standard list for the language (include "%L").
#
# ~/.XCompose is read by the apps themselves when they start (foot, Qt,
# Chromium/Electron via libxkbcommon; GTK apps like Zen and Nautilus with
# GTK's own compose support): after a change, restart the app.
#
# Generated here, not a file in config/: the name and email come from the
# machine's settings (my.user.fullName, my.git.email: home/my.nix), so
# they never land in this public repo. Linux only (home/linux.nix).
{ config, lib, ... }:

let
  # An XCompose result is a quoted string: a " or \ inside needs a \
  # in front. lib.escape puts a backslash before each listed character.
  quote = s: "\"${lib.escape [ "\\" "\"" ] s}\"";

  # A line for a sequence, or nothing when the machine has no value.
  # lib.optional: a one-element list if the condition holds, else [ ].
  line = keys: value:
    lib.optional (value != null) "<Multi_key> ${keys} : ${quote value}";
in
{
  # home.file."<path>".text: Home Manager writes the file into the Nix
  # store and links it to ~/<path>.
  home.file.".XCompose".text = lib.concatStringsSep "\n" ([
    "# Made by Home Manager (home/compose.nix in the nixconfig repo)."
    ""
    "# The standard sequences for this language (accents, symbols)."
    "include \"%L\""
    ""
    "# Who I am"
  ]
  ++ line "<space> <n>" config.my.user.fullName
  ++ line "<space> <e>" config.my.git.email
  ) + "\n";
}
