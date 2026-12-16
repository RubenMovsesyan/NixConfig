hl.config({
    input = {
        kb_layout    = "us",
        kb_options   = "altwin:swap_lalt_lwin",
        -- Key repeat, like Omarchy: start repeating after 250 ms, then 40
        -- times a second (Hyprland's defaults: 600 ms, 25/s).
        repeat_delay = 250,
        repeat_rate  = 40,
        follow_mouse = 1,
        touchpad = {
            natural_scroll = true,
            -- Touchpad scroll is way faster than a MacBook's out of the box.
            -- Safe to set globally: the touchpad subsection only applies to
            -- touchpad-class devices, so the MX Master's wheel is untouched.
            -- (Do NOT use input.scroll_factor here -- that one hits all pointers.)
            scroll_factor = 0.25,
        },
    },
})

-- Pointer speed must be scoped per-device. input.sensitivity is a global
-- default applied to every pointer, so setting it there would also speed up
-- the MX Master 3S and the TrackPoint. This laptop's touchpad only.
-- Device blocks naming a device that isn't present are ignored, so this is
-- inert on the desktop.
hl.device({
    name        = "syna8018:00-06cb:ce67-touchpad",
    sensitivity = 0.1,
})

-- The global kb_options above swaps Alt/Super so the bluetooth MX KEYS S
-- (Mac layout) feels right. The keyboard behind the KVM's Logi Bolt receiver
-- is a PC layout, so undo the swap for that device only. kb_options in a
-- device block replaces the global value rather than appending to it.
-- Inert on machines where this receiver isn't present.
hl.device({
    name       = "logitech-usb-receiver",
    kb_layout  = "us",
    kb_options = "",
})
