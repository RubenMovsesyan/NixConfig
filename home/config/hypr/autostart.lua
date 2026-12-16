-- exec-once: run once at Hyprland startup
hl.on("hyprland.start", function()
    hl.exec_cmd("waybar")
    hl.exec_cmd("waybar-monitor-watch.sh")
    hl.exec_cmd("mako")
    hl.exec_cmd("swayosd-server")
    hl.exec_cmd("elephant")
    hl.exec_cmd("bash -c 'sleep 2 && walker --gapplication-service'")
    -- wallpaper daemon: awww on Arch, swww on Ubuntu (compatible CLI)
    hl.exec_cmd("bash -c 'command -v awww-daemon >/dev/null 2>&1 && exec awww-daemon || exec swww-daemon'")
end)

-- exec: run on every reload (and at startup via both events)
local function reload_exec()
    hl.exec_cmd("bash -c 'sleep 1 && random-bg.sh'")
end

hl.on("hyprland.start",    reload_exec)
hl.on("config.reloaded",   reload_exec)
