-- my.bind: hl.bind plus a description, for the key bindings cheat sheet
-- (Super+K, home/bin/keybindings-menu, a Walker menu). Write descriptions as
-- "Section: what it does"; the sheet groups by the part before the colon.
-- A binding made with plain hl.bind has no description and isn't listed.
--
--   my.bind("SUPER + Q", "Windows: Close", hl.dsp.window.close())
--   my.bind("XF86AudioMute", "Media: Mute", hl.dsp.exec_cmd("..."), { locked = true })
--
-- The menu can also run a binding: `hyprctl eval "my.run('SUPER + Q')"`.
-- Hyprland's own list (hyprctl binds -j) doesn't say what a Lua binding
-- does, so every binding's action is kept here too, by its keys.

my = my or {}
my.binds = {}

-- "super + shift + q" and "SHIFT + SUPER + Q" are the same keys: write them
-- one way (modifiers in a fixed order, upper case) to look them up.
local order = { SUPER = 1, SHIFT = 2, CTRL = 3, ALT = 4 }
local function canonical(keys)
    local mods, key = {}, nil
    for raw in keys:gmatch("[^+]+") do
        local part = raw:match("^%s*(.-)%s*$"):upper()  -- trimmed, upper case
        if order[part] then table.insert(mods, part) else key = part end
    end
    table.sort(mods, function(a, b) return order[a] < order[b] end)
    table.insert(mods, key)
    return table.concat(mods, " + ")
end

function my.bind(keys, description, action, opts)
    opts = opts or {}
    opts.description = description
    hl.bind(keys, action, opts)
    my.binds[canonical(keys)] = action
end

function my.run(keys)
    local action = my.binds[canonical(keys)]
    if action then hl.dispatch(action) end
end
