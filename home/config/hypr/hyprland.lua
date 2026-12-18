-- Hyprland config (Lua) — requires Hyprland >= 0.55
-- Split into modules, each required below.

terminal = "foot"  -- global used by bindings modules

hl.monitor({
    output   = "desc:ASUSTek COMPUTER INC ASUS VG34V <serial>",
    mode     = "3440x1440@165",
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
