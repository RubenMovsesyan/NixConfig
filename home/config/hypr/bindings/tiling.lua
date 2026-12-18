-- Window management, focus, and workspace navigation

-- Mouse: drag and resize
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Keyboard resize
hl.bind("SUPER + equal",       hl.dsp.window.resize({ x =  40, y =   0 }), { repeating = true })
hl.bind("SUPER + minus",       hl.dsp.window.resize({ x = -40, y =   0 }), { repeating = true })
hl.bind("SUPER + SHIFT + equal", hl.dsp.window.resize({ x =   0, y =  40 }), { repeating = true })
hl.bind("SUPER + SHIFT + minus", hl.dsp.window.resize({ x =   0, y = -40 }), { repeating = true })

-- Toggle split orientation (non-consuming so the key also reaches the window)
hl.bind("SUPER + SHIFT + down", hl.dsp.layout("togglesplit"), { non_consuming = true })

-- Window focus
hl.bind("ALT + h", hl.dsp.focus({ direction = "left"  }), {})
hl.bind("ALT + l", hl.dsp.focus({ direction = "right" }), {})
hl.bind("ALT + k", hl.dsp.focus({ direction = "up"    }), {})
hl.bind("ALT + j", hl.dsp.focus({ direction = "down"  }), {})

-- Core window actions
hl.bind("SUPER + RETURN",   hl.dsp.exec_cmd(terminal),                    {})
hl.bind("SUPER + Q",        hl.dsp.window.close(),                        {})
hl.bind("SUPER + SPACE",    hl.dsp.exec_cmd("walker"),                    {})
hl.bind("SUPER + F",        hl.dsp.window.fullscreen(),                   {})
hl.bind("SUPER + CTRL + F",   hl.dsp.window.float({ action = "toggle" }),   {})

-- Workspace switching and window-to-workspace (1-10, key 0 = workspace 10)
for i = 1, 10 do
    local key = i % 10
    hl.bind("SUPER + "       .. key, hl.dsp.focus({ workspace = i }),          {})
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }),    {})
end

-- Workspaces with something on them (on this monitor), in order, wrapping
-- around: Super+Tab forward, Super+Shift+Tab back, Super+Ctrl+Tab back to
-- the one before. The mouse wheel with Super does the same.
hl.bind("SUPER + TAB",          hl.dsp.focus({ workspace = "m+1" }), {})
hl.bind("SUPER + SHIFT + TAB",  hl.dsp.focus({ workspace = "m-1" }), {})
hl.bind("SUPER + CTRL + TAB",   hl.dsp.focus({ workspace = "previous_per_monitor" }), {})
hl.bind("SUPER + mouse_down",   hl.dsp.focus({ workspace = "m+1" }), {})
hl.bind("SUPER + mouse_up",     hl.dsp.focus({ workspace = "m-1" }), {})

-- Scratchpad: a hidden workspace that shows over the current one.
-- Super+S shows / hides it; Super+Alt+S sends the focused window there
-- (Super+Shift+<number> brings one back to a normal workspace).
hl.bind("SUPER + S",       hl.dsp.workspace.toggle_special("scratchpad"), {})
hl.bind("SUPER + ALT + S", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }), {})

-- Maximize: the window fills the workspace, the bar stays (Super+F is
-- true fullscreen). Again to undo.
hl.bind("SUPER + M", hl.dsp.window.fullscreen({ mode = "maximized" }), {})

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

hl.bind("SUPER + O", pop_out, {})
-- Also by name, for scripts: hyprctl eval 'my.pop_out()'
my = my or {}
my.pop_out = pop_out
