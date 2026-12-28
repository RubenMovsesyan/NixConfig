hl.config({
    input = {
        kb_layout    = "us",
        -- compose:caps: Caps Lock is the compose key (home/compose.nix has
        -- the sequences: Caps, space, e types my email). No Caps Lock.
        kb_options   = "altwin:swap_lalt_lwin,compose:caps",
        -- Key repeat, like Omarchy: start repeating after 250 ms, then 40
        -- times a second (Hyprland's defaults: 600 ms, 25/s).
        repeat_delay = 250,
        repeat_rate  = 40,
        follow_mouse = 1,
        -- No pointer acceleration for mice: the same hand movement always
        -- moves the pointer the same distance (libinput's default,
        -- "adaptive", made aiming in games like Minecraft feel off).
        -- This hits every pointer, so the touchpads below opt back in
        -- to "adaptive", which suits a touchpad better.
        accel_profile = "flat",
        -- Faster pointer for every mouse (-1 to 1, default 0). With the
        -- flat profile it's a plain multiplier: 0.35 is about 1.35x. The
        -- touchpads below set their own sensitivity, so this doesn't
        -- change them; it does speed up the laptop's TrackPoint.
        sensitivity = 0.35,
        -- Like my Mac (and my Omarchy setup before this config).
        touchpad = {
            natural_scroll = true,
            -- Touchpad scroll is way faster than a MacBook's out of the box.
            -- Safe to set globally: the touchpad subsection only applies to
            -- touchpad-class devices, so the MX Master's wheel is untouched.
            -- (Do NOT use input.scroll_factor here -- that one hits all pointers.)
            scroll_factor = 0.2,
            -- Three-finger drag, as on a Mac: three fingers on the pad
            -- hold the button, so moving them drags (windows, text, files).
            -- It takes over three-finger swipes: the 3-finger gestures in
            -- gestures.lua only work with this off (0).
            drag_3fg = 1,
        },
    },
})

-- Apple Magic Trackpad (the desktop): faster pointer (-1 to 1, default 0).
-- It shows up as two devices; set both.
-- accel_profile: keep acceleration on touchpads (input.accel_profile is flat).
hl.device({ name = "apple-inc.-magic-trackpad",   sensitivity = 0.35, accel_profile = "adaptive" })
hl.device({ name = "apple-inc.-magic-trackpad-1", sensitivity = 0.35, accel_profile = "adaptive" })

-- A device block's sensitivity replaces the global input.sensitivity (the
-- mice's speed) for that device only. This laptop's touchpad only.
-- Device blocks naming a device that isn't present are ignored, so this is
-- inert on the desktop.
hl.device({
    name        = "syna8018:00-06cb:ce67-touchpad",
    sensitivity = 0.1,
    accel_profile = "adaptive",
})

-- The global kb_options above swaps Alt/Super so the bluetooth MX KEYS S
-- (Mac layout) feels right. The keyboard behind the KVM's Logi Bolt receiver
-- is a PC layout, so undo the swap for that device only. kb_options in a
-- device block replaces the global value rather than appending to it.
-- Inert on machines where this receiver isn't present.
-- compose:caps again here, as this replaces the global options.
hl.device({
    name       = "logitech-usb-receiver",
    kb_layout  = "us",
    kb_options = "compose:caps",
})
