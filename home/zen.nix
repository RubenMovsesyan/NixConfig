# Zen browser, set up by its flake's Home Manager module
# (github:0xc000022070/zen-browser-flake, input `zen-browser` in flake.nix).
# The module installs Zen and manages its profile, so settings live here
# instead of being clicked together after installing. For now: keyboard
# shortcuts. More defaults (settings, extensions) can follow (NOTES.md).
#
# The profile: the module writes ~/.config/zen/profiles.ini with one
# profile, "default", in ~/.config/zen/default. A Zen started before this
# made its own (randomly named) profile folder: move it to `default` once,
# with Zen closed, to keep its bookmarks, logins and tabs.
{ inputs, ... }:

let
  # A shortcut with Super (+ Shift) and a letter. Zen calls Super "meta".
  super = id: key: { inherit id key; modifiers.meta = true; };
  superShift = id: key: { inherit id key; modifiers = { meta = true; shift = true; }; };
in
{
  # The module itself; "beta" is Zen's normal release (the one we had).
  imports = [ inputs.zen-browser.homeModules.beta ];

  programs.zen-browser = {
    enable = true;

    profiles.default = {
      id = 0;
      isDefault = true;

      # Written into the profile's customKeys.json, the file Zen's
      # Settings -> Keyboard shortcuts edits. Each entry REPLACES that
      # shortcut's key (Ctrl+T no longer opens a tab: Super+T does);
      # shortcuts not listed keep their keys, also ones changed in Zen.
      # Zen reads the file at start and locks it while running: a rebuild
      # that changes these skips them while Zen is open (close it first).
      # The ids are Firefox's <key> ids (in Zen: about:keyboard).
      # Hyprland must not bind these keys, or Zen never gets them
      # (home/config/hypr/bindings/).
      keyboardShortcuts = [
        (super "key_newNavigatorTab" "t") # new tab
        (super "focusURLBar" "l") # open location (the address bar)
        (super "key_close" "w") # close tab
        (superShift "key_undoCloseTab" "t") # reopen the last closed tab
        (superShift "key_privatebrowsing" "p") # new private window
      ];
    };
  };
}
