-- Media keys. Volume, mic and brightness go through Quickshell (`qs ipc
-- call ...`, see home/config/quickshell/audio/Audio.qml), which changes the
-- value, keeps the volume limit (100%, or 150% with boost) and shows the
-- OSD. locked = also works on the lock screen; repeating = holding repeats.
my.bind("XF86AudioRaiseVolume", "Media: Volume up",  hl.dsp.exec_cmd("qs ipc call audio up"),        { locked = true, repeating = true })
my.bind("XF86AudioLowerVolume", "Media: Volume down",  hl.dsp.exec_cmd("qs ipc call audio down"),      { locked = true, repeating = true })
my.bind("XF86AudioMute", "Media: Mute",         hl.dsp.exec_cmd("qs ipc call audio mute"),      { locked = true })
my.bind("XF86AudioMicMute", "Media: Mute the microphone",      hl.dsp.exec_cmd("qs ipc call audio micMute"),   { locked = true })
my.bind("XF86MonBrightnessUp", "Media: Brightness up",   hl.dsp.exec_cmd("qs ipc call brightness up"),   { locked = true, repeating = true })
my.bind("XF86MonBrightnessDown", "Media: Brightness down", hl.dsp.exec_cmd("qs ipc call brightness down"), { locked = true, repeating = true })

-- Play/pause, next, previous: whatever player is active (playerctl, MPRIS).
my.bind("XF86AudioPlay", "Media: Play / pause",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
my.bind("XF86AudioPause", "Media: Play / pause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
my.bind("XF86AudioNext", "Media: Next track",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
my.bind("XF86AudioPrev", "Media: Previous track",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
