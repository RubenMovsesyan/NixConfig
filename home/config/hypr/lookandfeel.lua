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
})
