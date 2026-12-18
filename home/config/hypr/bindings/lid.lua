-- The laptop lid: Quickshell decides what closing it does (the display
-- popup's "When the lid closes"; home/config/quickshell/display/Display.qml).
-- "switch:on" = closed. locked = also while the screen is locked.
-- Plain hl.bind (no description): not a key, so not in the cheat sheet.
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("qs ipc call display lid closed"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("qs ipc call display lid open"),   { locked = true })
