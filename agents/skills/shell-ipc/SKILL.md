---
name: shell-ipc
description: >
  Talking to the user through the desktop shell (Quickshell bar) and
  controlling it from commands: a short message in the bar's pill, a pill
  with a button that runs a command, desktop notifications, volume,
  microphone, brightness, do-not-disturb, the notification history, drives,
  the capture menu, the Displays popup, night light, the lid, reloading
  the theme. Use to tell
  the user something finished, to offer them an action, or to script the
  bar; also when changing the bar's QML (~/.config/quickshell).
---

# The shell (Quickshell) from the command line

The bar and its popups are Quickshell (QML), live from
`$NIXCONFIG/home/config/quickshell/` (`~/.config/quickshell`). Each part
listens for commands with `qs ipc call <target> <function> [args...]`.
Every current target and function: `~/.agents/skills/this-machine/ipc.md`
(generated from the QML at the last rebuild); live list: `qs ipc show`.

## Telling the user something

Prefer the **status pill** for short results of your own work: it slides
out under the clock, stays a moment and doesn't pile up in history.

```sh
qs ipc call status message 󰄬 "Build finished"
qs ipc call status offer 󰐲 "Report ready" Open "xdg-open ~/report.pdf"
```

`offer` adds a button: clicking the pill runs the command with `sh -c`
as the user. Icons are Nerd Font glyphs (one character), or "" for none.
Use an offer instead of acting when the user should decide (opening
something, applying a change). Never put a sudo command in an offer.

For something the user must not miss later, a **notification** (kept in
the bell's history):

```sh
notify-send -a "Claude" "Tests failed" "3 failures in parser_test"
notify-send -u critical -a "Claude" "Disk almost full"
```

The app name (`-a`) is what per-app rules (show/digest/quiet) key on. Don't
spam: one notification per finished task, not per step.

## Controlling things

```sh
qs ipc call audio up | down | mute | micMute          # also shows the OSD
qs ipc call brightness up | down
qs ipc call notifications toggleDnd | panel | dismissAll
qs ipc call notifications unread                      # prints a number
qs ipc call display plan                              # monitors/lid state
qs ipc call display settings                          # Displays popup (monitors)
qs ipc call capture menu                              # screenshot/record menu
qs ipc call drives toggle                             # removable drives panel
qs ipc call theme reload                              # after a theme change
qs ipc call fingerprint open                          # fingerprints dialog
```

Exact volumes and devices: `wpctl status`, `wpctl set-volume @DEFAULT_AUDIO_SINK@ 40%`.

## Changing the bar

- Files: `shell.qml` (entry), `Theme.qml` (colours/fonts, from the
  theme's `theme.json`; never hard-code colours, use `Theme.*`), `bar/`,
  `ui/` (shared popup + controls), one folder per feature with its state
  singleton (`Net`, `Bt`, `Audio`, `Power`, `Display`, `Monitors`, `Notifs`,
  `Drives`, `Capture`, `Status`, `Update`: the config update icon by the
  clock, read from `nixconfig-status`'s file).
- A new IPC function: add it to that feature's `IpcHandler { target: ... }`.
- Quickshell (started by Hyprland's autostart as `qs`) reloads on save.
  Its warnings and errors: `qs log` (the running instance's log). Restart
  it: `qs kill; hyprctl dispatch 'hl.dsp.exec_cmd("qs")'`. After editing,
  check the bar still shows: a QML error can leave it blank.
- `shell.qml` starts with `//@ pragma UseQApplication`: the tray apps'
  right-click menus (platform menus, `QsMenuAnchor`) need it. Changing a
  pragma needs a full restart (a live reload of it crashes once).
- The tray (`bar/Tray.qml`): an arrow shows when apps are in it; hover
  opens it, a click on the arrow keeps it open; the apps' menus come from
  the apps (dbusmenu). An icon the icon theme lacks gets a glyph instead.
- The widgets' own settings (notification rules, DND, sounds) live in
  `~/.local/state/quickshell/`: runtime state, not the repo.
