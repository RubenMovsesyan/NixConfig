-- Window management, focus, and workspace navigation

-- Mouse: drag and resize
my.bind("SUPER + mouse:272", "Mouse: Move a window (drag)",   hl.dsp.window.drag(),   { mouse = true })
my.bind("SUPER + mouse:273", "Mouse: Resize a window (right-drag)", hl.dsp.window.resize(), { mouse = true })

-- Keyboard resize
my.bind("SUPER + equal",         "Windows: Wider", hl.dsp.window.resize({ x =  40, y =   0 }), { repeating = true })
my.bind("SUPER + minus",         "Windows: Narrower", hl.dsp.window.resize({ x = -40, y =   0 }), { repeating = true })
my.bind("SUPER + SHIFT + equal", "Windows: Taller", hl.dsp.window.resize({ x =   0, y =  40 }), { repeating = true })
my.bind("SUPER + SHIFT + minus", "Windows: Shorter", hl.dsp.window.resize({ x =   0, y = -40 }), { repeating = true })

-- Toggle split orientation (non-consuming so the key also reaches the window)
my.bind("SUPER + SHIFT + down", "Windows: Split the other way", hl.dsp.layout("togglesplit"), { non_consuming = true })

-- Window focus
my.bind("ALT + h", "Windows: Focus left", hl.dsp.focus({ direction = "left"  }))
my.bind("ALT + l", "Windows: Focus right", hl.dsp.focus({ direction = "right" }))
my.bind("ALT + k", "Windows: Focus up", hl.dsp.focus({ direction = "up"    }))
my.bind("ALT + j", "Windows: Focus down", hl.dsp.focus({ direction = "down"  }))

-- Core window actions
my.bind("SUPER + RETURN",   "Apps: Terminal", hl.dsp.exec_cmd(terminal))
my.bind("SUPER + Q",        "Windows: Close", hl.dsp.window.close())
my.bind("SUPER + SPACE",    "Apps: Launcher", hl.dsp.exec_cmd("walker"))
my.bind("SUPER + F",        "Windows: Fullscreen", hl.dsp.window.fullscreen())
my.bind("SUPER + CTRL + F", "Windows: Float / tile", hl.dsp.window.float({ action = "toggle" }))

-- Workspace switching and window-to-workspace (1-10, key 0 = workspace 10)
for i = 1, 10 do
    local key = i % 10
    my.bind("SUPER + "         .. key, "Workspaces: Go to " .. i,          hl.dsp.focus({ workspace = i }))
    my.bind("SUPER + SHIFT + " .. key, "Workspaces: Move window to " .. i, hl.dsp.window.move({ workspace = i }))
end

-- Workspaces with something on them (on this monitor), in order, wrapping
-- around: Super+Tab forward, Super+Shift+Tab back, Super+Ctrl+Tab back to
-- the one before. The mouse wheel with Super does the same.
my.bind("SUPER + TAB",         "Workspaces: Next", hl.dsp.focus({ workspace = "m+1" }))
my.bind("SUPER + SHIFT + TAB", "Workspaces: Previous", hl.dsp.focus({ workspace = "m-1" }))
my.bind("SUPER + CTRL + TAB",  "Workspaces: Back to the last one", hl.dsp.focus({ workspace = "previous_per_monitor" }))
my.bind("SUPER + mouse_down",  "Mouse: Next workspace (wheel)", hl.dsp.focus({ workspace = "m+1" }))
my.bind("SUPER + mouse_up",    "Mouse: Previous workspace (wheel)", hl.dsp.focus({ workspace = "m-1" }))

-- Scratchpad: a hidden workspace that shows over the current one.
-- Super+S shows / hides it; Super+Alt+S sends the focused window there
-- (Super+Shift+<number> brings one back to a normal workspace).
my.bind("SUPER + S",       "Workspaces: Show / hide the scratchpad", hl.dsp.workspace.toggle_special("scratchpad"))
my.bind("SUPER + ALT + S", "Workspaces: Send window to the scratchpad", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))

-- Maximize: the window fills the workspace, the bar stays (Super+F is
-- true fullscreen). Again to undo.
my.bind("SUPER + M", "Windows: Maximize (bar stays)", hl.dsp.window.fullscreen({ mode = "maximized" }))

-- Pop out (Super+O): the window floats, small, in the bottom-right corner,
-- and is pinned (shown on every workspace): a video, a chat. Again: back
-- into the tiles. The "pop" tag remembers which windows were popped out
-- (a window that was floating before stays floating).
local function popped(w)
    for _, tag in ipairs(w.tags or {}) do
        if tag == "pop" then return true end
    end
    return false
end

local function pop_out()
    local w = hl.get_active_window()
    if not w then return end
    local target = "address:" .. w.address

    if popped(w) then
        hl.dispatch(hl.dsp.window.pin({ window = target }))
        hl.dispatch(hl.dsp.window.float({ window = target, action = "toggle" }))
        hl.dispatch(hl.dsp.window.tag({ window = target, tag = "-pop" }))
        return
    end
    if w.floating or w.pinned then return end -- already floating: leave it

    -- A maximized (1) or fullscreen (2) window can't be pinned: undo that first.
    if w.fullscreen == 1 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized" }))
    elseif w.fullscreen == 2 then
        hl.dispatch(hl.dsp.window.fullscreen())
    end

    local m = w.monitor or hl.get_active_monitor()
    local width, height = math.floor(m.width * 0.3), math.floor(m.height * 0.3)
    local margin = 16
    hl.dispatch(hl.dsp.window.float({ window = target, action = "toggle" }))
    hl.dispatch(hl.dsp.window.resize({ window = target, x = width, y = height }))
    hl.dispatch(hl.dsp.window.move({
        window = target,
        x = m.x + m.width - width - margin,
        y = m.y + m.height - height - margin,
    }))
    hl.dispatch(hl.dsp.window.pin({ window = target }))
    hl.dispatch(hl.dsp.window.tag({ window = target, tag = "+pop" }))
end

my.bind("SUPER + O", "Windows: Pop out (small, on every workspace)", pop_out)
-- Also by name, for scripts: hyprctl eval 'my.pop_out()'
my = my or {}
my.pop_out = pop_out
