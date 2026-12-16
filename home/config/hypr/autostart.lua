-- exec-once: run once at Hyprland startup
hl.on("hyprland.start", function()
    hl.exec_cmd("qs")   -- Quickshell: bar, popups, OSD (home/config/quickshell)
    hl.exec_cmd("mako")
    hl.exec_cmd("elephant")
    hl.exec_cmd("bash -c 'sleep 2 && walker --gapplication-service'")
end)
