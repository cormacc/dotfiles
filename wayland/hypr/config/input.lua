-- Input devices, as in ~/.config/sway/input.conf.
-- See https://wiki.hypr.land/configuring/core/devices/

hl.config({
    input = {
        -- US first, as we are usually docked with a US-layout keyboard.
        -- Binds resolve against the first layout, as in sway.
        kb_layout  = "us,ie,gb",
        kb_variant = "",
        kb_model   = "",
        kb_options = "caps:escape_shifted_capslock",
        kb_rules   = "",

        -- sway: focus_follows_mouse no. Click to move keyboard focus.
        follow_mouse = 2,

        sensitivity = 0,

        touchpad = {
            disable_while_typing = true,
            tap_to_click         = true,
            natural_scroll       = true,
        },
    },

    cursor = {
        -- sway: seat seat0 hide_cursor 5000
        inactive_timeout = 5,
    },

    binds = {
        -- sway: workspace back_and_forth keeps cycling between two workspaces.
        allow_workspace_cycles = true,
        -- Directional focus steps through a group's tabs first, like moving
        -- focus inside a sway tabbed container.
        movefocus_cycles_groupfirst = true,
    },
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})
