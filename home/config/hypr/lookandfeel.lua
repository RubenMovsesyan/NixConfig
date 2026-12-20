-- The theme's look: gaps, border, rounding, window animations. Generated
-- by home/theming/hyprland.nix from the theme (themes/<name>).
local home       = os.getenv("HOME")
local theme_file = home .. "/.config/hypr/current_theme.lua"

local f = io.open(theme_file, "r")
if f then
    f:close()
    dofile(theme_file)
end

-- Layers (everything that isn't a normal window: the bar's panels, Walker,
-- the cheat sheet, notification popups, the screenshot thumbnail) appear
-- and disappear at once, in every theme: no slide or fade from Hyprland.
-- (Animations we want, like the notifications sliding in, are drawn by
-- Quickshell itself.) Set after the theme, so a theme can't turn them on.
-- monitorAdded: a screen zooms in when it appears, also at startup, which
-- would break the boot splash -> desktop handover (modules/desktop/
-- startup.nix): off too.
for _, leaf in ipairs({ "layers", "layersIn", "layersOut",
                        "fadeLayers", "fadeLayersIn", "fadeLayersOut",
                        "monitorAdded" }) do
    hl.animation({ leaf = leaf, enabled = false })
end

-- Layout settings (not theme-specific)
hl.config({
    general = {
        layout = "dwindle",
    },

    dwindle = {
        force_split    = 0,
        preserve_split = true,
    },

    -- If the lock screen crashes, Hyprland keeps the screen locked (its
    -- "lockscreen app died" page). This lets a new hyprlock take over: from
    -- another console (Ctrl+Alt+F2, log in) run
    --   hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'
    -- and unlock as usual on Ctrl+Alt+F1. (Hyprland's page also offers
    -- `hyprctl --instance 0 eval 'hl.clear_crashed_lockscreen()'`, which
    -- unlocks without a password.)
    misc = {
        disable_hyprland_logo = true, -- hyprpaper draws the wallpaper
        allow_session_lock_restore = true,
    },
    -- No "please donate" popup at startup, and no "what's new" popup
    -- after a Hyprland update.
    ecosystem = {
        no_donation_nag = true,
        no_update_news = true,
    },
})
