local function send_shortcut_once(mods, key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down", window = "activewindow" }))

    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up", window = "activewindow" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

my.bind("SUPER + C", "Clipboard: Copy (any app)", send_shortcut_once("CTRL", "Insert"))
my.bind("SUPER + V", "Clipboard: Paste (any app)", send_shortcut_once("SHIFT", "Insert"))
my.bind("SUPER + X", "Clipboard: Cut (any app)", send_shortcut_once("CTRL", "X"))
