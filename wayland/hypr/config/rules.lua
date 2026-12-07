-- Window rules, from ~/.config/sway/config.d/98-application-defaults.conf
-- and the upstream example.
-- See https://wiki.hypr.land/configuring/core/rules/window-rules/
--
-- Hyprland floats dialogs, pop-ups and modal windows itself, so sway's
-- window_role and window_type rules have no equivalent here.

local function float(name, match, extra)
    local rule = { name = name, match = match, float = true }
    for k, v in pairs(extra or {}) do
        rule[k] = v
    end
    hl.window_rule(rule)
end

-- Upstream: ignore maximise requests from all applications.
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Upstream: fix some dragging issues with XWayland.
hl.window_rule({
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

-- sway: seat * shortcuts_inhibitor disable. Chromium requests a shortcut
-- inhibitor for every --app window.
hl.window_rule({
    name  = "no-shortcuts-inhibit",
    match = { class = ".*" },
    no_shortcuts_inhibit = true,
})

-- File dialogs
float("file-dialog", { title = "(?:Open|Save) (?:File|Folder|As)" }, { size = { 800, 600 } })
float("save-file", { title = "Save File" })

-- Specific applications
float("lxappearance", { class = "lxappearance" })
float("pamac-manager", { class = "pamac-manager" })
float("blueberry", { class = "blueberry.py" })
float("dragon-drop", { class = "dragon-drop" }, { pin = true })
float("firefox-library", { class = "firefox", title = "^Library$" }, { pin = true })
float("thunderbird-reminder", { class = "thunderbird", title = ".*Reminder" })
float("floating-shell", { class = "floating_shell" }, { pin = true })
float("picture-in-picture", { title = "^Picture[ -]in[ -][Pp]icture$" }, { pin = true })
float("around", { class = "around" }, { pin = true })
float("xsensors", { class = "xsensors" })
float("screen-share-notice", { title = ".* is sharing your screen\\." })
float("wlay", { title = "^wlay$" })

-- sway moves Firefox's sharing indicator to the scratchpad.
float("firefox-sharing-indicator", { title = "Firefox .*— Sharing Indicator" },
      { workspace = "special:scratchpad silent" })
