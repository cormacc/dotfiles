-- Hyprland config, based on the example config of Hyprland 0.57
-- (share/hypr/hyprland.lua in the Hyprland package). Changes from the example
-- are our terminal, window-management and workspace keys (as in
-- ~/.config/sway/config), Noctalia's IPC binds and layer rules, and the
-- removal of the example programs (kitty, dolphin, hyprlauncher, playerctl).
--
-- Noctalia starts from hyprland.start (Noctalia's documented Hyprland setup),
-- so it runs and stops with Hyprland, inside the login session. The event
-- fires once, not on reload. See ~/.config/sway/config for why it is not a
-- systemd user service.
--
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/configuring/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/configuring/core/monitors/
-- kanshi (wayland/kanshi/config) sets the layout of known outputs; this rule
-- covers any other output. A config reload can apply this rule again, so the
-- config.reloaded handler below makes kanshi apply its profile again.
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})


---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal = "foot"
local ipc      = "noctalia msg "
local menu     = ipc .. "panel-toggle launcher"


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/configuring/core/autostart/

-- Noctalia: bar, notifications, applets, wallpaper.
hl.on("hyprland.start", function()
    hl.exec_cmd("noctalia")
    -- Output profiles (wayland/kanshi/config); started here for the same
    -- reason as Noctalia.
    hl.exec_cmd("kanshi")
end)

-- kanshi applies a profile only when an output connects or disconnects, and
-- `kanshictl reload` applies the matching profile again.
hl.on("config.reloaded", function()
    hl.exec_cmd("kanshictl reload")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/configuring/core/environment-variables/

-- uwsm sources ~/.config/uwsm/env (wayland/hypr/hypr.nix) for the session
-- environment, including the Home Manager cursor size, so none is set here.


-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/
-- Please note permission changes here require a Hyprland restart and are not applied on-the-fly
-- for security reasons

-- hl.config({
--   ecosystem = {
--     enforce_permissions = true,
--   },
-- })

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/configuring/core/config-options/
hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 20,

        border_size = 2,

        col = {
            active_border   = { colors = {"rgba(33ccffee)", "rgba(00ff99ee)"}, angle = 45 },
            inactive_border = "rgba(595959aa)",
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- Please see https://wiki.hypr.land/configuring/extra/tearing/ before you turn this on
        allow_tearing = false,

        layout = "dwindle",
    },

    decoration = {
        rounding       = 10,
        rounding_power = 2,

        -- Change transparency of focused and unfocused windows
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        blur = {
            enabled   = true,
            size      = 3,
            passes    = 1,
            vibrancy  = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Default curves and animations, see https://wiki.hypr.land/configuring/core/animations/
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

-- Default springs
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

-- Ref https://wiki.hypr.land/configuring/core/rules/workspace-rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/configuring/layouts/scrolling-layout/ for more
hl.config({
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = -1,    -- Set to 0 or 1 to disable the anime mascot wallpapers
        disable_hyprland_logo   = false, -- If true disables the random hyprland logo / anime girl background. :(
        -- Noctalia's idle screen-off turns outputs back on at resume, but a
        -- config reload while they are off loses the resume, and its
        -- Hyprland request can time out. Let input wake them as well.
        key_press_enables_dpms  = true,
        mouse_move_enables_dpms = true,
    },
})


----------------
---- LAYERS ----
----------------

hl.config({
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true, -- Set to false to make newly mapped top layers render below existing covering fullscreen window
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        -- Irish first on built-in keyboards; the Glove80 rule below puts US
        -- first on that keyboard.
        kb_layout  = "ie,us",
        kb_variant = "",
        kb_model   = "",
        -- Both Shift keys together switch layout, as in the greeter.
        kb_options = "caps:escape_shifted_capslock,grp:shifts_toggle",
        kb_rules   = "",

        follow_mouse = 2, -- sway: focus_follows_mouse no

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            disable_while_typing = true,
            tap_to_click         = true,
            natural_scroll       = true,
        },
    },

    binds = {
        -- mainMod + Tab returns to the previous workspace on each press, as in sway.
        allow_workspace_cycles = true,
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- Example per-device config
-- See https://wiki.hypr.land/configuring/core/devices/ for more
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

-- The Glove80 firmware assumes a US host layout, so US first on it. Each
-- keyboard keeps its own layout. Hyprland names a device by its lower-case
-- name with dashes (sway: 5824:10203:MoErgo_Glove80_Left_Keyboard); check
-- with `hyprctl devices`.
hl.device({
    name       = "moergo-glove80-left-keyboard",
    kb_layout  = "us,ie",
    kb_options = "caps:escape_shifted_capslock,grp:shifts_toggle",
})


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/configuring/core/binds/ for more
hl.bind(mainMod .. " + Return",         hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.reload_config())
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())

-- Layout (dwindle). sway's layout stacking/tabbed ($mod+s, $mod+w), focus
-- parent ($mod+a) and global fullscreen have no Hyprland equivalent.
hl.bind(mainMod .. " + B", hl.dsp.layout("preselect r")) -- sway: splith
hl.bind(mainMod .. " + V", hl.dsp.layout("preselect d")) -- sway: splitv
hl.bind(mainMod .. " + E", hl.dsp.layout("togglesplit")) -- sway: layout toggle split
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mainMod .. " + SHIFT + space", hl.dsp.window.float({ action = "toggle" }))

-- sway: focus mode_toggle. Move focus to the other kind of window.
hl.bind(mainMod .. " + space", function()
    local w = hl.get_active_window()
    if w and w.floating then
        hl.dispatch(hl.dsp.window.cycle_next({ tiled = true }))
    else
        hl.dispatch(hl.dsp.window.cycle_next({ floating = true }))
    end
end)

-- Move focus, the window and the workspace with mainMod + arrow or vim keys
for dir, keys in pairs({ left = { "left", "H" }, down = { "down", "J" }, up = { "up", "K" }, right = { "right", "L" } }) do
    for _, key in ipairs(keys) do
        hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ direction = dir }))
        hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
        hl.bind(mainMod .. " + ALT + " .. key,   hl.dsp.workspace.move({ monitor = dir }))
    end
end

-- Switch workspaces with mainMod + [0-9] (1-10) and mainMod + [F1-F10] (11-20)
-- Move active window to a workspace, and follow it, with SHIFT added
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,                 hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key,         hl.dsp.window.move({ workspace = i, follow = true }))
    hl.bind(mainMod .. " + F" .. i,                  hl.dsp.focus({ workspace = i + 10 }))
    hl.bind(mainMod .. " + SHIFT + F" .. i,          hl.dsp.window.move({ workspace = i + 10, follow = true }))
end
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))

-- Workspace-to-output assignments, as in ~/.config/sway/config: the desk
-- monitors by description (make, model and serial), as in
-- ~/.config/kanshi/config. A workspace whose output is not connected opens
-- on the focused output.
local workspace_outputs = {
    ["eDP-1"]                                     = { 1, 2, 3, 11, 12, 13 },
    ["desc:LG Electronics LG Ultra HD 0x00029A09"] = { 4, 5, 14, 15 },        -- left
    ["desc:LG Electronics LG HDR 4K 402NTEP5D292"] = { 6, 7, 8, 16, 17, 18 }, -- centre
    ["desc:LG Electronics LG Ultra HD 0x00063275"] = { 9, 10, 19, 20 },       -- right
}
for output, workspaces in pairs(workspace_outputs) do
    for _, ws in ipairs(workspaces) do
        hl.workspace_rule({ workspace = tostring(ws), monitor = output })
    end
end

-- Scratchpad (special workspace)
hl.bind(mainMod .. " + minus",         hl.dsp.workspace.toggle_special("scratchpad"))
hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Escape closes a focused floating shell; the key also reaches the window.
hl.bind("Escape", function()
    local w = hl.get_active_window()
    if w and w.class == "floating_shell" then
        hl.dispatch(hl.dsp.window.close())
    end
end, { release = true, non_consuming = true })

-- Resize mode
local resize = "resize"
hl.bind(mainMod .. " + R", hl.dsp.submap(resize))
hl.define_submap(resize, function()
    for _, r in ipairs({ { "left", "H", -1, 0 }, { "down", "J", 0, 1 }, { "up", "K", 0, -1 }, { "right", "L", 1, 0 } }) do
        for _, key in ipairs({ r[1], r[2] }) do
            hl.bind(key,              hl.dsp.window.resize({ x = r[3] * 10, y = r[4] * 10, relative = true }), { repeating = true })
            hl.bind("SHIFT + " .. key, hl.dsp.window.resize({ x = r[3] * 50, y = r[4] * 50, relative = true }), { repeating = true })
        end
    end
    hl.bind("Return", hl.dsp.submap("reset"))
    hl.bind("Escape", hl.dsp.submap("reset"))
end)

-- Noctalia IPC
-- See https://docs.noctalia.dev/ (compositor settings: Hyprland)
hl.bind(mainMod .. " + D",         hl.dsp.exec_cmd(menu))
hl.bind("ALT + space",              hl.dsp.exec_cmd(menu))
hl.bind("XF86Search",               hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(ipc .. "panel-toggle clipboard"))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd(ipc .. "panel-toggle session"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd(ipc .. "bar-toggle"))
hl.bind(mainMod .. " + comma",     hl.dsp.exec_cmd(ipc .. "settings-toggle"))
hl.bind("ALT + Tab",                hl.dsp.exec_cmd(ipc .. "window-switcher hold"))
hl.bind("ALT + SHIFT + Tab",        hl.dsp.exec_cmd(ipc .. "window-switcher hold reverse"))
hl.bind("Print",                    hl.dsp.exec_cmd(ipc .. "screenshot-region"))

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(ipc .. "volume-up"),       { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(ipc .. "volume-down"),     { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(ipc .. "volume-mute"),     { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(ipc .. "mic-mute"),        { locked = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd(ipc .. "brightness-up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd(ipc .. "brightness-down"), { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd(ipc .. "media next"),     { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(ipc .. "media toggle"),   { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd(ipc .. "media toggle"),   { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd(ipc .. "media previous"), { locked = true })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Layer rules also return a handle.
-- local overlayLayerRule = hl.layer_rule({
--     name  = "no-anim-overlay",
--     match = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })
-- overlayLayerRule:set_enabled(false)

-- Don't allow applications to inhibit shortcuts (sway: seat * shortcuts_inhibitor
-- disable). Chromium requests an inhibitor for every --app window.
hl.window_rule({
    name  = "no-shortcuts-inhibit",
    match = { class = ".*" },
    no_shortcuts_inhibit = true,
})

hl.window_rule({
    name  = "floating-shell",
    match = { class = "floating_shell" },
    float = true,
    pin   = true,
})

-- Noctalia settings window (Noctalia: compositor settings for Hyprland)
hl.window_rule({
    name  = "noctalia-settings",
    match = { class = "dev.noctalia.Noctalia" },
    float = true,
    size  = "monitor_w*0.5625 monitor_h*0.85",
})

-- Noctalia animates its own surfaces; Hyprland's layer animations on top of
-- them cause glitches. Noctalia asks for this rule even without blur.
hl.layer_rule({
    name  = "noctalia-no-anim",
    match = {
        namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    no_anim = true,
})

-- Blur behind Noctalia's bar, panels, dock and notifications
hl.layer_rule({
    name  = "noctalia-blur",
    match = {
        namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    ignore_alpha = 0.5,
    blur         = true,
    blur_popups  = true,
})

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})
