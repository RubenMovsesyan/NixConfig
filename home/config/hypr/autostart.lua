-- exec-once: run once at Hyprland startup
-- After a boot, greetd starts the desktop without a password
-- (DESKTOP_STARTUP_LOCK=1) and Quickshell locks it as soon as it's up
-- (modules/desktop/startup.nix). Until then no key binding works: an empty
-- submap (a separate set of bindings: one that does nothing, as Hyprland
-- only knows a submap that has a binding); the lock switches back to the
-- normal bindings once it holds the screen.
local boot_lock = os.getenv("DESKTOP_STARTUP_LOCK") == "1"
if boot_lock then
    hl.define_submap("startup", function()
        hl.bind("SUPER + F24", hl.dsp.submap("startup"))
    end)
end

hl.on("hyprland.start", function()
    if boot_lock then hl.dispatch(hl.dsp.submap("startup")) end
    -- First on screen: the blurred wallpaper (as the boot splash showed),
    -- under Quickshell's startup cover/lock while it starts. The cover
    -- swaps it for the sharp one (quickshell/startup/StartupCover.qml).
    -- startup_wallpaper: the command, from hypr/current_theme.lua.
    if startup_wallpaper then hl.exec_cmd(startup_wallpaper) end
    hl.exec_cmd("qs")   -- Quickshell: bar, popups, OSD (home/config/quickshell)
    hl.exec_cmd("elephant")
    -- In case Quickshell doesn't start: after 10 s the sharp wallpaper and,
    -- after a boot (greetd starts the desktop without a password, with
    -- DESKTOP_STARTUP_LOCK=1; Quickshell normally locks it), hyprlock,
    -- then the normal key bindings back.
    -- [s]waybg: a pattern that doesn't match this command itself.
    hl.exec_cmd([[sleep 10; systemctl --user start wallpaper.service; pkill -f '[s]waybg.*wallpaper-blurred'; ]]
        .. [[[ "$DESKTOP_STARTUP_LOCK" = 1 ] && [ ! -e "$XDG_RUNTIME_DIR/startup-locked-$HYPRLAND_INSTANCE_SIGNATURE" ] ]]
        .. [[&& { hyprlock; hyprctl dispatch 'hl.dsp.submap("reset")'; }]])
    -- Walker runs as a user service (home/theming/walker.nix), restarted
    -- when its theme changes.
end)
