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

hl.window_rule({
    name   = "floating_tui",
    match  = { class = "floating-tui-.*" },
    float  = true,
    center = true,
    size   = "1080 800",
})

hl.window_rule({
    name   = "floating_tui_ghostty",
    match  = { class = "com.mitchellh.ghostty", title = "floating-tui-.*" },
    float  = true,
    center = true,
    size   = "1080 800",
})

hl.window_rule({
    name  = "zen_pip",
    match = { class = "zen", title = "Picture-in-Picture" },
    float = true,
    pin   = true,
})
