-- TUI quick-launch (float-or-focus via launch-tui.sh)
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("launch-tui.sh btop"),                              {})
hl.bind("SUPER + SHIFT + A", hl.dsp.exec_cmd("launch-tui.sh wiremix"),                           {})
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("rfkill unblock bluetooth; launch-tui.sh bluetui"), {})
-- Wi-Fi: nmtui (NetworkManager's TUI). impala needs iwd, which we don't use.
hl.bind("SUPER + SHIFT + W", hl.dsp.exec_cmd("rfkill unblock wifi; launch-tui.sh nmtui"), {})

-- Walker modes
hl.bind("SUPER + CTRL + SPACE",         hl.dsp.exec_cmd("walker -m symbols"), {})
hl.bind("SUPER + CTRL + ALT + SPACE",   hl.dsp.exec_cmd("walker -m unicode"), {})

-- Utility launchers
hl.bind("SUPER + CTRL + N",     hl.dsp.exec_cmd("nightlight.sh"),                              {})
hl.bind("SUPER + CTRL + T",     hl.dsp.exec_cmd("theme-walker"),                               {})
hl.bind("SUPER + ALT + SPACE",  hl.dsp.exec_cmd("package-menu-walker"),                        {})
hl.bind("SUPER + Escape",       hl.dsp.exec_cmd("power-menu-walker"),                          {})
hl.bind("SUPER + CTRL + grave", hl.dsp.exec_cmd("switch-term-walker"),                         {})
hl.bind("SUPER + CTRL + P",     hl.dsp.exec_cmd("hyprshot -m region --clipboard-only"), {})

-- Notifications
hl.bind("SUPER + comma",         hl.dsp.exec_cmd("makoctl dismiss"),       {})
hl.bind("SUPER + SHIFT + comma", hl.dsp.exec_cmd("makoctl dismiss --all"), {})
