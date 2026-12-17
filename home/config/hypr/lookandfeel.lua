-- Load the active theme (symlink managed by theme.sh)
local home       = os.getenv("HOME")
local theme_file = home .. "/.config/hypr/current_theme.lua"

local f = io.open(theme_file, "r")
if f then
    f:close()
    dofile(theme_file)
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
        allow_session_lock_restore = true,
    },
})
