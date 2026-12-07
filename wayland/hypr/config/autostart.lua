-- Autostart, as in ~/.config/sway/autostarts.conf.
-- See https://wiki.hypr.land/configuring/core/autostart/
--
-- Hyprland starts graphical-session.target itself, so the Home Manager user
-- services (blueman-applet, wob, wlsunset) start without help from here.

local defs = require("defs")

hl.on("hyprland.start", function()
    hl.exec_cmd(defs.app("nm-applet"))
    hl.exec_cmd(defs.app("swaync"))
    -- Style comes from the shared ~/.config/waybar/style.css default.
    hl.exec_cmd(defs.app("waybar -c ~/.config/hypr/waybar-hyprland.jsonc"))
    -- Clipboard history for the SUPER + SHIFT + P picker.
    hl.exec_cmd(defs.app("wl-paste --watch cliphist store"))
    -- Dropbox client; installed only on some hosts.
    hl.exec_cmd("command -v maestral_qt >/dev/null && exec " .. defs.app("maestral_qt"))
end)
