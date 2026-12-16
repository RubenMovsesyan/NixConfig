-- Media keys. Volume, mic and brightness go through Quickshell (`qs ipc
-- call ...`, see home/config/quickshell/audio/Audio.qml), which changes the
-- value, keeps the volume limit (100%, or 150% with boost) and shows the
-- OSD. locked = also works on the lock screen; repeating = holding repeats.
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("qs ipc call audio up"),        { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("qs ipc call audio down"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("qs ipc call audio mute"),      { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("qs ipc call audio micMute"),   { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("qs ipc call brightness up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs ipc call brightness down"), { locked = true, repeating = true })

-- Play/pause, next, previous: whatever player is active (playerctl, MPRIS).
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
