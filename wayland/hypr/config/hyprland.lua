-- Hyprland configuration.
-- Started from the upstream example config (Hyprland 0.57) and aligned with
-- the sway configuration in ~/.config/sway: the same keys do the same things
-- in both compositors.
-- See https://wiki.hypr.land/configuring/
--
-- Each `require` runs in its own scope, so an error in one module does not
-- stop the others from loading. Put environment variables in
-- ~/.config/uwsm/env, not here (see hypr.nix).

require("monitors")
require("look")
require("input")
require("rules")
require("autostart")
require("keybinds")
require("modes")
