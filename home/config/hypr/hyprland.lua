-- Hyprland config (Lua) — requires Hyprland >= 0.55
-- Split into modules, each required below.

terminal = "foot"  -- global used by bindings modules

-- ASUS VG34V: this laptop (hostname lt14-rmovs002) can't drive 165Hz, so cap
-- it at 60 here. Any other machine (e.g. the desktop) defaults to 165Hz.
local asus_hz = io.popen("hostname"):read("*l") == "lt14-rmovs002" and 60 or 165

local function is_ubuntu()
    local f = io.open("/etc/os-release", "r")
    if not f then return false end
    local content = f:read("*all")
    f:close()
    return string.find(content, "Ubuntu") ~= nil
end

hl.monitor({
    output   = "desc:ASUSTek COMPUTER INC ASUS VG34V <serial>",
    mode     = "3440x1440@" .. asus_hz,
    position = "auto",
    scale    = 1,
})

-- Laptop panel: AU Optronics 2240x1400 at 14" (~189 PPI). Without an explicit
-- rule Hyprland's `auto` scale buckets that to 1.5, then snaps to 1.4583 (the
-- nearest scale dividing into whole logical pixels), giving a cramped 1536x960.
-- Pin 1.25 -> 1792x1120. Only these scales divide 2240x1400 cleanly:
-- 1.0, 1.1666667, 1.25, 1.3333333, 1.4, 1.4583333, 1.6, 1.75, 2.0.
hl.monitor({
    output   = "desc:AU Optronics 0xA195",
    mode     = "preferred",
    position = "auto",
    scale    = 1.25,
})

-- Work monitor: LG ULTRAGEAR (3440x1440@85). Keyed by description so it only
-- matches this physical monitor and never affects the home display.
hl.monitor({
    output   = "desc:LG Electronics LG ULTRAGEAR <serial>",
    mode     = "3440x1440@85",
    position = "auto",
    scale    = 1,
})

-- Laptop panel (fedora tp): BOE 1920x1080 at 13.3" (~162 PPI). 1.5 divides
-- cleanly (1920/1.5=1280, 1080/1.5=720), unlike the AU Optronics panel above,
-- so pin it explicitly instead of relying on Hyprland's `auto` bucketing.
hl.monitor({
    output   = "desc:BOE 0x07C9",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- if is_ubuntu() then
--     os.execute("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=Hyprland")
--     os.execute("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=Hyprland")
--     os.execute("systemctl --user restart xdg-desktop-portal")
-- end

require("envs")
require("autostart")
require("lookandfeel")
require("workspaces")
require("input")
require("windows")
require("bindings.tiling")
require("bindings.clipboard")
require("bindings.media")
require("bindings.quicklaunch")
