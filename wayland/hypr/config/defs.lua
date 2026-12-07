-- Shared definitions for the other modules. Values mirror
-- ~/.config/sway/definitions.conf and the sway theme so that both
-- compositors launch the same programs and look alike.

local M = {}

-- A uwsm-managed session runs Hyprland in the wayland-wm@<id>.service unit.
-- Reading our own cgroup is cheap and cannot block, unlike `uwsm check`.
local function in_uwsm_session()
    local f = io.open("/proc/self/cgroup", "r")
    if not f then
        return false
    end
    local cgroup = f:read("a")
    f:close()
    return cgroup:find("wayland-wm@", 1, true) ~= nil
end

M.uwsm = in_uwsm_session()

-- uwsm asks that applications run in their own units, not as children of the
-- compositor unit. Use this only for long-running programs, not for
-- pipelines or short one-shot commands.
function M.app(cmd)
    if M.uwsm then
        return "uwsm app -- " .. cmd
    end
    return cmd
end

M.mod = "SUPER"
M.alt = "ALT"

-- Programs (sway: $term, $term_cwd, $term_float, $menu)
M.term = "ghostty"
-- kitty, because ghostty only accepts a reverse-DNS class.
M.term_float = "kitty --class floating_shell -o initial_window_width=82c -o initial_window_height=25c"
M.menu = M.uwsm and "fuzzel --launch-prefix='uwsm app --'" or "fuzzel"
M.lock = "pidof hyprlock || hyprlock"

-- sway: $clipboard
M.clipboard = [[cliphist list | rofi -dmenu -p "Select item to copy" -lines 10 | cliphist decode | wl-copy]]

-- Overlay bar (wob) socket, served by the Home Manager wob service.
M.wob_socket = "${XDG_RUNTIME_DIR}/wob.sock"

M.scripts = os.getenv("HOME") .. "/.config/hypr/scripts"
M.sway_scripts = os.getenv("HOME") .. "/.config/sway/scripts"

-- Monitors (sway: keybindings.d/display.conf)
M.monitors = {
    left     = "desc:LG Electronics LG Ultra HD 0x00029A09",
    centre   = "desc:LG Electronics LG HDR 4K 402NTEP5D292",
    right    = "desc:LG Electronics LG Ultra HD 0x00063275",
    internal = "eDP-1",
}

-- Colours (sway: themes/matcha-blue/theme.conf)
M.colours = {
    background = "rgb(14161b)", -- color0
    selection  = "rgb(282a2b)", -- color1
    muted      = "rgb(41535b)", -- color3
    text       = "rgb(eeeeee)", -- color6
    urgent     = "rgb(cd3f45)", -- color8
    accent     = "rgb(3498db)", -- color13
}

return M
