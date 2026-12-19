-- Hyprland config (Lua) — requires Hyprland >= 0.55
-- Split into modules, each required below.

terminal = "foot"  -- global used by bindings modules

-- Screens. Shared config: every screen at its best mode, placed next to
-- the others, at Hyprland's automatic scale. A machine's own rules (mode,
-- scale, position, rotation... per monitor) are written by the Displays
-- popup (Quickshell, display/Monitors.qml) to ~/.local/state/hypr/monitors.lua:
-- NOT in the repo (which monitors a machine has is its own business, see
-- NOTES.md "Public repo, private machines") and never touched by Nix, so
-- they survive rebuilds. Rules there for a named monitor
-- (`output = "desc:..."`) take precedence over this one.
-- ~/.config/hypr/monitors.lua is the old place: read only while the
-- popup's file doesn't exist yet.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

local function load_if_exists(path)
    local f = io.open(path, "r")
    if not f then return false end
    f:close()
    dofile(path)
    return true
end
local home = os.getenv("HOME")
if not load_if_exists(home .. "/.local/state/hypr/monitors.lua") then
    load_if_exists(home .. "/.config/hypr/monitors.lua")
end

require("envs")
require("autostart")
require("lookandfeel")
require("workspaces")
require("input")
require("gestures")
require("windows")
require("bindings.bind")      -- my.bind, used by the files below
require("bindings.tiling")
require("bindings.clipboard")
require("bindings.media")
require("bindings.quicklaunch")
require("bindings.lid")
