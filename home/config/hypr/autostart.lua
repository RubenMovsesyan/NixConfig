-- exec-once: run once at Hyprland startup
hl.on("hyprland.start", function()
    hl.exec_cmd("qs")   -- Quickshell: bar, popups, OSD (home/config/quickshell)
    hl.exec_cmd("elephant")
    -- Walker runs as a user service (home/theming/walker.nix), restarted
    -- when its theme changes.
end)
