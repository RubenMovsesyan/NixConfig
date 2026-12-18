-- Touchpad gestures, copied from my Omarchy setup (its default gestures).
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
-- hl.gesture({ fingers, direction, action }): action is one of Hyprland's
-- built-in ones ("fullscreen", "workspace", ...) or a Lua function.
-- Workspace switches aren't animated, so a swipe switches when it ends.
--
-- Note: with three-finger drag on (input.lua, drag_3fg), three fingers
-- drag instead of swiping, so the 3-finger gestures here don't fire.

-- Three fingers left / right: previous / next workspace, empty ones too
-- ("r-1" / "r+1": relative by number).
hl.gesture({ fingers = 3, direction = "left",
             action = function() hl.dispatch(hl.dsp.focus({ workspace = "r-1" })) end })
hl.gesture({ fingers = 3, direction = "right",
             action = function() hl.dispatch(hl.dsp.focus({ workspace = "r+1" })) end })

-- Four fingers left / right: take the focused window to the previous /
-- next workspace (and go along).
hl.gesture({ fingers = 4, direction = "left",
             action = function() hl.dispatch(hl.dsp.window.move({ workspace = "r-1" })) end })
hl.gesture({ fingers = 4, direction = "right",
             action = function() hl.dispatch(hl.dsp.window.move({ workspace = "r+1" })) end })

-- Four fingers down: fullscreen on / off.
hl.gesture({ fingers = 4, direction = "down", action = "fullscreen" })
