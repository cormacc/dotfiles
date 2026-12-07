-- Monitors and workspace placement.
-- See https://wiki.hypr.land/configuring/core/monitors/
--
-- The layouts mirror the display mode in ~/.config/sway/keybindings.d/display.conf.
-- Hyprland accepts only scales that give an integer logical size, so the
-- scales differ slightly from the sway ones (1.6 here, 1.625 in sway).

local defs = require("defs")
local mon = defs.monitors

local M = {}

-- Each layout is a list of monitor rules. A rule for an output replaces the
-- earlier rule for the same output string, so every layout states each
-- monitor in full.
M.layouts = {
    -- Internal display only.
    internal = {
        { output = mon.internal, mode = "preferred", position = "0x0", scale = 2 },
        { output = mon.left,     disabled = true },
        { output = mon.centre,   disabled = true },
        { output = mon.right,    disabled = true },
    },

    -- XPS 15 below three external monitors; the outer two are portrait.
    xps15 = {
        { output = mon.left,     disabled = false, mode = "3840x2160", position = "0x0",       scale = 1.6, transform = 3 },
        { output = mon.centre,   disabled = false, mode = "3840x2160", position = "1362x0",    scale = 1.6 },
        { output = mon.right,    disabled = false, mode = "3840x2160", position = "3762x0",    scale = 1.6, transform = 3 },
        { output = mon.internal, mode = "3456x2160", position = "1698x1362", scale = 2 },
    },

    -- P53 below three external monitors, with mixed scales.
    p53 = {
        { output = mon.left,     disabled = false, mode = "3840x2160", position = "0x0",       scale = 2,        transform = 3 },
        { output = mon.centre,   disabled = false, mode = "3840x2160", position = "1080x0",    scale = 1.666667 },
        { output = mon.right,    disabled = false, mode = "3840x2160", position = "3384x0",    scale = 1.666667, transform = 3 },
        { output = mon.internal, mode = "preferred", position = "1387x1296", scale = 2.5 },
    },
}

function M.apply(name)
    for _, rule in ipairs(M.layouts[name]) do
        hl.monitor(rule)
    end
end

-- Any other monitor: preferred mode, placed automatically.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

M.apply("xps15")

-- Workspace placement, as in sway.
local placement = {
    [mon.internal] = { 1, 2, 3, 11, 12, 13 },
    [mon.left]     = { 4, 5, 14, 15 },
    [mon.centre]   = { 6, 7, 8, 16, 17, 18 },
    [mon.right]    = { 9, 10, 19, 20 },
}
for output, workspaces in pairs(placement) do
    for _, ws in ipairs(workspaces) do
        hl.workspace_rule({ workspace = tostring(ws), monitor = output })
    end
end

return M
