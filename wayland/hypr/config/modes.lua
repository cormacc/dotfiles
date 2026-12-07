-- Modes from ~/.config/sway/keybindings.d/, as Hyprland submaps.
-- See https://wiki.hypr.land/configuring/core/binds/submaps/
--
-- Submap names show in the waybar hyprland/submap module, so each name lists
-- its keys, as the sway mode names do. A submap defined with "reset" returns
-- to the global keymap after any of its binds runs.

local d = require("defs")
local monitors = require("monitors")
local mod = d.mod

local function exec(cmd)
    return hl.dsp.exec_cmd(cmd)
end

local function exit_keys(...)
    for _, key in ipairs({ ... }) do
        hl.bind(key, hl.dsp.submap("reset"))
    end
end

----------------
--- LAUNCHER ---
----------------

local launch = "Launch: (w/W)eb (e/E)ditor (v)m (f)iles"
hl.bind(mod .. " + X", hl.dsp.submap(launch), { description = "Launcher mode" })
hl.define_submap(launch, "reset", function()
    hl.bind("W",         exec(d.app("chromium")))
    hl.bind("SHIFT + W", exec(d.app("firefox")))
    hl.bind("E",         exec(d.app("emacs")))
    hl.bind("SHIFT + E", exec(d.app("code")))
    hl.bind("V",         exec(d.app("virt-manager")))
    hl.bind("F",         exec(d.app(d.term .. " -e ranger")))
    exit_keys("Return", "Escape")
end)

---------------
--- DISPLAY ---
---------------

local display = "Display: (i)nternal (x)ps15 (p)53"
hl.bind("XF86Display",         hl.dsp.submap(display))
hl.bind(mod .. " + P",         hl.dsp.submap(display), { description = "Display mode" })
hl.bind(mod .. " + SHIFT + D", hl.dsp.submap(display), { description = "Display mode" })
hl.define_submap(display, "reset", function()
    hl.bind("I", function() monitors.apply("internal") end)
    hl.bind("X", function() monitors.apply("xps15") end)
    hl.bind("P", function() monitors.apply("p53") end)
    exit_keys("Escape")
end)

-----------------
--- RECORDING ---
-----------------

local recorder = d.scripts .. "/recorder.sh"
local recording = "Record: (r) area, (R) area with audio"
hl.bind(mod .. " + SHIFT + R", hl.dsp.submap(recording), { description = "Recording mode" })
hl.define_submap(recording, "reset", function()
    hl.bind("R",         exec(recorder))
    hl.bind("SHIFT + R", exec(recorder .. " -a"))
    exit_keys("Escape")
end)
hl.bind(mod .. " + Escape", exec("pkill -x --signal SIGINT wf-recorder"), { description = "Stop recording" })

--------------
--- RESIZE ---
--------------

local resize = "Resize: arrows/hjkl (Shift for more), +/- gaps"
local resize_keys = {
    { keys = { "left",  "H" }, x = -1, y =  0 },
    { keys = { "down",  "J" }, x =  0, y =  1 },
    { keys = { "up",    "K" }, x =  0, y = -1 },
    { keys = { "right", "L" }, x =  1, y =  0 },
}

-- sway changes the gaps of the current workspace; this changes the global
-- inner gaps until the next config reload.
local gaps_in = hl.get_config("general.gaps_in")
gaps_in = type(gaps_in) == "table" and (gaps_in.top or 0) or tonumber(gaps_in) or 0
local function change_gaps(delta)
    gaps_in = math.max(0, gaps_in + delta)
    hl.config({ general = { gaps_in = gaps_in } })
end

hl.bind(mod .. " + R", hl.dsp.submap(resize), { description = "Resize mode" })
hl.define_submap(resize, function()
    for _, r in ipairs(resize_keys) do
        for _, key in ipairs(r.keys) do
            hl.bind(key, hl.dsp.window.resize({ x = r.x * 10, y = r.y * 10, relative = true }), { repeating = true })
            hl.bind("SHIFT + " .. key, hl.dsp.window.resize({ x = r.x * 50, y = r.y * 50, relative = true }), { repeating = true })
        end
    end
    hl.bind("minus", function() change_gaps(-5) end, { repeating = true })
    hl.bind("plus",  function() change_gaps(5) end,  { repeating = true })
    exit_keys("Return", "Escape")
end)

------------------
--- SCREENSHOT ---
------------------

local screenshot = d.scripts .. "/screenshot.sh"
local shot = "Screenshot: (o)utput (p)ick, Shift to upload"
hl.bind("Print", hl.dsp.submap(shot), { description = "Screenshot mode" })
hl.define_submap(shot, "reset", function()
    hl.bind("O",         exec(screenshot .. " output edit"))
    hl.bind("SHIFT + O", exec(screenshot .. " output upload"))
    hl.bind("P",         exec(screenshot .. " area edit"))
    hl.bind("SHIFT + P", exec(screenshot .. " area upload"))
    exit_keys("Escape")
end)

----------------
--- SHUTDOWN ---
----------------

-- uwsm asks for `uwsm stop`, so that the session stops in order. Outside
-- uwsm, hyprshutdown closes applications before Hyprland exits.
local logout, poweroff, reboot
if d.uwsm then
    logout   = "uwsm stop"
    poweroff = "systemctl poweroff"
    reboot   = "systemctl reboot"
else
    logout   = "hyprshutdown"
    poweroff = "hyprshutdown -t 'Shutting down...' -p 'systemctl poweroff'"
    reboot   = "hyprshutdown -t 'Restarting...' -p 'systemctl reboot'"
end

local session = "Session: (l)ock (e)xit (u)suspend (r)eboot (s)hutdown"
hl.bind(mod .. " + SHIFT + E", hl.dsp.submap(session), { description = "Session mode" })
hl.define_submap(session, "reset", function()
    hl.bind("L", exec(d.lock))
    hl.bind("E", exec(logout))
    hl.bind("U", exec("systemctl suspend"))
    hl.bind("R", exec(reboot))
    hl.bind("S", exec(poweroff))
    exit_keys("Escape")
end)
