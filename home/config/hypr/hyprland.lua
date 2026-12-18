-- Hyprland config (Lua) — requires Hyprland >= 0.55
-- Split into modules, each required below.

terminal = "foot"  -- global used by bindings modules

-- Screens. Shared config: every screen at its best mode, placed next to
-- the others, at Hyprland's automatic scale. A machine's own rules (exact
-- mode, scale, position per monitor) go in ~/.config/hypr/monitors.lua,
-- which is NOT in the repo: which monitors a machine has is its own
-- business (NOTES.md, "Public repo, private machines"). Rules there for a
-- named monitor (`output = "desc:..."`) take precedence over this one.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

local monitors = os.getenv("HOME") .. "/.config/hypr/monitors.lua"
local f = io.open(monitors, "r")
if f then
    f:close()
    dofile(monitors)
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
