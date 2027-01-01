hl.window_rule({
    name  = "walker_float",
    match = { class = "walker" },
    float = true,
})

hl.window_rule({
    name   = "localsend_float",
    match  = { class = "localsend" },
    float  = true,
    center = true,
    size   = "40% 60%",
})

-- Quickshell's dialogs (normal windows, app id org.quickshell)
hl.window_rule({
    name   = "quickshell_fingerprints",
    match  = { class = "org.quickshell", title = "Fingerprints" },
    float  = true,
    center = true,
})

hl.window_rule({
    name   = "floating_tui",
    match  = { class = "floating-tui-.*" },
    float  = true,
    center = true,
    size   = "1080 800",
})

hl.window_rule({
    name  = "zen_pip",
    match = { class = "zen.*", title = "Picture-in-Picture" }, -- zen or zen-beta
    float = true,
    pin   = true,
})

-- Satty (drawing on a screenshot): a window of its own over the others.
hl.window_rule({
    name   = "satty_float",
    match  = { class = "com.gabm.satty" },
    float  = true,
    center = true,
})

-- Any fullscreen window keeps the screen awake (games, videos): many games
-- (through Proton, XWayland) never ask. The bar's idle timers respect it.
hl.window_rule({
    name         = "fullscreen_awake",
    match        = { class = ".*" },
    idle_inhibit = "fullscreen",
})
