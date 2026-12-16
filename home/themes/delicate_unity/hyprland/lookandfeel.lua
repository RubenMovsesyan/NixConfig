local home = os.getenv("HOME")

font   = "CaskaydiaCove Nerd Font Mono"
bg_dir = home .. "/.local/share/dotfiles/themes/delicate_unity/backgrounds"

hl.config({
    general = {
        gaps_in     = 3,
        gaps_out    = 5,
        border_size = 1,
        col = {
            active_border = { colors = {"rgba(AD8B51ff)", "rgba(8C4242ee)"}, angle = 45 },
        },
    },

    decoration = {
        rounding = 0,
    },

    animations = {
        enabled = true,
    },

    misc = {
        disable_hyprland_logo = true,
    },
})

hl.curve("snappy", { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })

hl.animation({ leaf = "workspaces", enabled = false })
hl.animation({ leaf = "windows",    enabled = true, speed = 2, bezier = "snappy", style = "popin 87%" })
hl.animation({ leaf = "fadeIn",     enabled = true, speed = 2, bezier = "snappy" })
hl.animation({ leaf = "fadeOut",    enabled = true, speed = 2, bezier = "snappy" })
