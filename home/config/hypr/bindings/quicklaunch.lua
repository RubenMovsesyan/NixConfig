-- TUI quick-launch (float-or-focus via launch-tui.sh)
my.bind("SUPER + ALT + T", "Apps: System monitor (btop)", hl.dsp.exec_cmd("launch-tui.sh btop"))
-- Audio, Bluetooth and Wi-Fi controls: Quickshell, later. (nmtui, part of
-- NetworkManager, still works for Wi-Fi when run in a terminal.)

-- Walker modes
my.bind("SUPER + CTRL + SPACE", "Apps: Symbols and emoji",         hl.dsp.exec_cmd("walker -m symbols"))
my.bind("SUPER + CTRL + ALT + SPACE", "Apps: Unicode characters",   hl.dsp.exec_cmd("walker -m unicode"))

-- Utility launchers
my.bind("SUPER + CTRL + N", "System: Night light",     hl.dsp.exec_cmd("nightlight.sh"))
my.bind("SUPER + Escape", "System: Power menu",       hl.dsp.exec_cmd("power-menu-walker"))
my.bind("SUPER + SHIFT + F", "Apps: Files",    hl.dsp.exec_cmd("nautilus --new-window")) -- file manager
my.bind("SUPER + CTRL + D", "System: Drives",     hl.dsp.exec_cmd("qs ipc call drives toggle")) -- drives popup
my.bind("SUPER + CTRL + L", "System: Lock",     hl.dsp.exec_cmd("loginctl lock-session"),                      {}) -- lock (hyprlock, via hypridle)
-- Clipboard history (walker's clipboard provider; elephant records it).
-- Enter pastes the item into the window you were in (home/bin/clipboard-paste).
my.bind("SUPER + SHIFT + V", "Clipboard: History (Enter pastes)", hl.dsp.exec_cmd("walker -m clipboard"))
my.bind("SUPER + CTRL + P", "Capture: Screenshot (drag a region or click a window)",     hl.dsp.exec_cmd("screenshot smart"))          -- drag a region or click a window
my.bind("SUPER + CTRL + R", "Capture: Record / stop recording",     hl.dsp.exec_cmd("record toggle"))             -- record a region or window / stop
my.bind("SUPER + CTRL + T", "Capture: Text or QR code from the screen (copies it)", hl.dsp.exec_cmd("screen-text"))
my.bind("SUPER + CTRL + C", "Capture: Colour picker (copies the hex code)", hl.dsp.exec_cmd("colorpicker"))
my.bind("SUPER + ALT + P", "Capture: Capture menu",     hl.dsp.exec_cmd("qs ipc call capture menu"))  -- capture menu

-- Notifications
my.bind("SUPER + comma", "Notifications: Dismiss the newest",         hl.dsp.exec_cmd("qs ipc call notifications dismiss"),    {}) -- newest popup
my.bind("SUPER + SHIFT + comma", "Notifications: Dismiss all", hl.dsp.exec_cmd("qs ipc call notifications dismissAll")) -- all popups (kept in the history)
my.bind("SUPER + CTRL + comma", "Notifications: Do not disturb",  hl.dsp.exec_cmd("qs ipc call notifications toggleDnd"),  {}) -- do not disturb

-- Key bindings cheat sheet: a Walker menu (home/bin/keybindings-menu)
my.bind("SUPER + K", "System: Key bindings (this list)", hl.dsp.exec_cmd("keybindings-menu"))
