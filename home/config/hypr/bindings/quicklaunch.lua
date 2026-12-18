-- TUI quick-launch (float-or-focus via launch-tui.sh)
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("launch-tui.sh btop"),                              {})
-- Audio, Bluetooth and Wi-Fi controls: Quickshell, later. (nmtui, part of
-- NetworkManager, still works for Wi-Fi when run in a terminal.)

-- Walker modes
hl.bind("SUPER + CTRL + SPACE",         hl.dsp.exec_cmd("walker -m symbols"), {})
hl.bind("SUPER + CTRL + ALT + SPACE",   hl.dsp.exec_cmd("walker -m unicode"), {})

-- Utility launchers
hl.bind("SUPER + CTRL + N",     hl.dsp.exec_cmd("nightlight.sh"),                              {})
hl.bind("SUPER + Escape",       hl.dsp.exec_cmd("power-menu-walker"),                          {})
hl.bind("SUPER + SHIFT + F",    hl.dsp.exec_cmd("nautilus --new-window"), {}) -- file manager
hl.bind("SUPER + CTRL + D",     hl.dsp.exec_cmd("qs ipc call drives toggle"), {}) -- drives popup
hl.bind("SUPER + CTRL + L",     hl.dsp.exec_cmd("loginctl lock-session"),                      {}) -- lock (hyprlock, via hypridle)
-- Clipboard history (walker's clipboard provider; elephant records it)
hl.bind("SUPER + CTRL + V",     hl.dsp.exec_cmd("walker -m clipboard"),                        {})
hl.bind("SUPER + CTRL + P",     hl.dsp.exec_cmd("screenshot smart"), {})          -- drag a region or click a window
hl.bind("SUPER + CTRL + R",     hl.dsp.exec_cmd("record toggle"), {})             -- record a region or window / stop
hl.bind("SUPER + SHIFT + P",    hl.dsp.exec_cmd("qs ipc call capture menu"), {})  -- capture menu

-- Notifications
hl.bind("SUPER + comma",         hl.dsp.exec_cmd("qs ipc call notifications dismiss"),    {}) -- newest popup
hl.bind("SUPER + SHIFT + comma", hl.dsp.exec_cmd("qs ipc call notifications dismissAll"), {}) -- all popups (kept in the history)
hl.bind("SUPER + CTRL + comma",  hl.dsp.exec_cmd("qs ipc call notifications toggleDnd"),  {}) -- do not disturb
