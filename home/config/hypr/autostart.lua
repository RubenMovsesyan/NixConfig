-- exec-once: run once at Hyprland startup
hl.on("hyprland.start", function()
    hl.exec_cmd("qs")   -- Quickshell: bar, popups, OSD (home/config/quickshell)
    hl.exec_cmd("elephant")
    -- The wallpaper: normally started by Quickshell's startup cover once
    -- it covers the screen (quickshell/startup/StartupCover.qml); this is
    -- in case Quickshell doesn't start.
    hl.exec_cmd("sh -c 'sleep 6; systemctl --user start wallpaper.service'")
    -- Walker runs as a user service (home/theming/walker.nix), restarted
    -- when its theme changes.
end)
