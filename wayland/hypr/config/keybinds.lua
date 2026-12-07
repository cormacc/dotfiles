-- Keybindings. These follow the sway configuration in ~/.config/sway
-- (navigation.conf, layout.conf, keybindings.d/) so that the same keys do
-- the same things in both compositors. Modes (sway) are submaps here; see
-- modes.lua.
-- See https://wiki.hypr.land/configuring/core/binds/ and
-- https://wiki.hypr.land/configuring/core/dispatchers/

local d = require("defs")
local mod = d.mod

local function exec(cmd)
    return hl.dsp.exec_cmd(cmd)
end

-- Directions: arrow keys and vim keys.
local directions = {
    { name = "left",  keys = { "left",  "H" } },
    { name = "down",  keys = { "down",  "J" } },
    { name = "up",    keys = { "up",    "K" } },
    { name = "right", keys = { "right", "L" } },
}

------------------
--- NAVIGATION ---
------------------

hl.bind(mod .. " + Q", hl.dsp.window.close(), { description = "Close window" })

for _, dir in ipairs(directions) do
    for _, key in ipairs(dir.keys) do
        hl.bind(mod .. " + " .. key, hl.dsp.focus({ direction = dir.name }))
        -- group_aware moves a window into and out of groups, as sway does
        -- with tabbed containers.
        hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir.name, group_aware = true }))
        hl.bind(mod .. " + ALT + " .. key, hl.dsp.workspace.move({ monitor = dir.name }))
    end
end

-- sway uses swayr for these two.
hl.bind("CTRL + ALT + Tab", exec(d.scripts .. "/switch-window.sh"), { description = "Pick a window" })
hl.bind("ALT + Tab", hl.dsp.focus({ urgent_or_last = true }), { description = "Urgent or last window" })
hl.bind(mod .. " + Tab", hl.dsp.focus({ workspace = "previous" }), { description = "Previous workspace" })

-- Workspaces 1-10 on the number keys, 11-20 on F1-F10.
-- Moving a window to a workspace follows it, as in sway ($focus_after_move).
for i = 1, 10 do
    local key = tostring(i % 10)
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = true }))

    local fkey = "F" .. i
    hl.bind(mod .. " + " .. fkey, hl.dsp.focus({ workspace = i + 10 }))
    hl.bind(mod .. " + SHIFT + " .. fkey, hl.dsp.window.move({ workspace = i + 10, follow = true }))
end

-- sway: focus mode_toggle. Hyprland has no tiling/floating focus toggle, so
-- cycle to the other kind of window.
hl.bind(mod .. " + space", function()
    local w = hl.get_active_window()
    if w and w.floating then
        hl.dispatch(hl.dsp.window.cycle_next({ tiled = true }))
    else
        hl.dispatch(hl.dsp.window.cycle_next({ floating = true }))
    end
end, { description = "Toggle focus between tiling and floating" })

-- sway: SUPER + A (focus parent) has no Hyprland equivalent.

-- Scroll through existing workspaces (upstream default).
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

--------------
--- LAYOUT ---
--------------

-- sway: splith / splitv. dwindle preselects the side for the next window.
hl.bind(mod .. " + B", hl.dsp.layout("preselect r"), { description = "Split horizontally" })
hl.bind(mod .. " + V", hl.dsp.layout("preselect d"), { description = "Split vertically" })

-- sway: layout stacking / layout tabbed. A Hyprland group is a tabbed
-- container; making one is idempotent, as in sway.
local function make_group()
    local w = hl.get_active_window()
    if w and not w.group then
        hl.dispatch(hl.dsp.group.toggle())
    end
end
hl.bind(mod .. " + S", make_group, { description = "Tabbed layout (group)" })
hl.bind(mod .. " + W", make_group, { description = "Tabbed layout (group)" })

-- sway: layout toggle split. In a group, this returns to a split layout.
hl.bind(mod .. " + E", function()
    local w = hl.get_active_window()
    if w and w.group then
        hl.dispatch(hl.dsp.group.toggle())
    else
        hl.dispatch(hl.dsp.layout("togglesplit"))
    end
end, { description = "Toggle split" })

hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Fullscreen" })
-- sway: fullscreen global. Hyprland cannot span outputs.
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Fullscreen" })

hl.bind(mod .. " + SHIFT + space", hl.dsp.window.float({ action = "toggle" }), { description = "Toggle floating" })

-- Output scale (sway: scripts/scale.sh). A runtime monitor rule lasts until
-- the next config reload.
local function rescale(delta)
    local m = hl.get_active_monitor()
    if not m then
        return
    end
    hl.monitor({
        output    = m.name,
        mode      = string.format("%dx%d@%.3f", m.width, m.height, m.refresh_rate),
        position  = string.format("%dx%d", m.x, m.y),
        transform = m.transform,
        scale     = m.scale + delta,
    })
end
hl.bind(d.alt .. " + plus",  function() rescale(0.25) end,  { description = "Scale up" })
hl.bind(d.alt .. " + minus", function() rescale(-0.25) end, { description = "Scale down" })

-- Escape closes a focused floating shell (sway: layout.conf). The key also
-- reaches the window.
hl.bind("Escape", function()
    local w = hl.get_active_window()
    if w and w.class == "floating_shell" then
        hl.dispatch(hl.dsp.window.close())
    end
end, { release = true, non_consuming = true })

-- Drag with SUPER + left button, resize with SUPER + right button
-- (sway: floating_modifier $mod normal).
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

------------------
--- SCRATCHPAD ---
------------------

hl.bind(mod .. " + SHIFT + minus", function()
    hl.dispatch(hl.dsp.window.float({ action = "set" }))
    hl.dispatch(hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))
end, { description = "Move window to scratchpad" })
hl.bind(mod .. " + minus", hl.dsp.workspace.toggle_special("scratchpad"), { description = "Toggle scratchpad" })

----------------
--- PROGRAMS ---
----------------

hl.bind(mod .. " + Return",         exec(d.app(d.term)), { description = "Terminal" })
hl.bind(mod .. " + SHIFT + Return", exec(d.app(d.term)), { description = "Terminal" })

hl.bind(mod .. " + D",      exec(d.menu), { description = "Launcher" })
hl.bind(d.alt .. " + space", exec(d.menu), { description = "Launcher" })
hl.bind("XF86Search",       exec(d.menu))

hl.bind(mod .. " + SHIFT + P", exec(d.clipboard), { description = "Clipboard history" })
hl.bind(mod .. " + SHIFT + N", exec("swaync-client -t -sw"), { description = "Notification centre" })

---------------
--- SESSION ---
---------------

hl.bind(mod .. " + SHIFT + C", hl.dsp.reload_config(), { description = "Reload configuration" })
hl.bind(mod .. " + SHIFT + B", exec("pkill -x -SIGUSR1 waybar"), { description = "Toggle waybar" })

-- Touchpad on/off (sway: input type:touchpad events toggle).
local touchpad_enabled = true
local function toggle_touchpad()
    touchpad_enabled = not touchpad_enabled
    for _, dev in ipairs(hl.get_devices()) do
        if dev.name and dev.name:lower():find("touchpad", 1, true) then
            hl.device({ name = dev.name, enabled = touchpad_enabled })
        end
    end
    hl.notification.create({
        text    = touchpad_enabled and "Touchpad enabled" or "Touchpad disabled",
        timeout = 1500,
    })
end
hl.bind("XF86TouchpadToggle", toggle_touchpad)
hl.bind(mod .. " + T", toggle_touchpad, { description = "Toggle touchpad" })

------------------
--- MEDIA KEYS ---
------------------

-- Volume and brightness levels go to the wob overlay bar, as in sway.
local wpctl_level = "wpctl get-volume @DEFAULT_AUDIO_SINK@ | grep '^Volume:' | cut -d : -f 2 | tr -d ' .'"
local media = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",
        exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ && " .. wpctl_level .. " > " .. d.wob_socket), media)
hl.bind("XF86AudioLowerVolume",
        exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && " .. wpctl_level .. " > " .. d.wob_socket), media)
hl.bind("XF86AudioMute",    exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),   { locked = true })
hl.bind("XF86AudioMicMute", exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

local brightness = d.sway_scripts .. "/brightness.sh"
hl.bind("XF86MonBrightnessUp",   exec(brightness .. " up > " .. d.wob_socket),   media)
hl.bind("XF86MonBrightnessDown", exec(brightness .. " down > " .. d.wob_socket), media)
