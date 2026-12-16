local home = os.getenv("HOME")

hl.env("QT_QPA_PLATFORMTHEME", "wayland")
-- Prepend to the existing PATH: on NixOS programs live in
-- /run/current-system/sw/bin and /etc/profiles/per-user/$USER/bin, not /usr/bin.
hl.env("PATH", home .. "/.local/bin:" .. os.getenv("PATH"))
