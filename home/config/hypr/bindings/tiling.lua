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
