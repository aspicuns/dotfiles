-- Hyprland Lua Config (Arch-Rust / 43PR Standard)

------------------
---- MONITORS ----
------------------
hl.monitor({
    output   = "eDP-1",
    mode     = "1920x1080@144",
    position = "0x0",
    scale    = 1,
})

hl.monitor({
    output   = "HDMI-A-1",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

---------------------
---- MY PROGRAMS ----
---------------------
local terminal    = "alacritty"
local fileManager = "thunar"
local menu        = [[rofi -show combi -combi-modi "drun,calc" -modi "combi,drun,calc" -no-history -no-persist-history -hint-result "= " -hint-welcome "" -calc-command "echo -n '{result}' | wl-copy"]]
local binDir      = os.getenv("HOME") .. "/dotfiles/bin"

-------------------
---- AUTOSTART ----
-------------------
hl.on("hyprland.start", function ()
    hl.exec_cmd("mako")
    hl.exec_cmd("udiskie --no-tray")
    hl.exec_cmd("quickshell")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 0")
    hl.exec_cmd("bluetoothctl power off")
    hl.exec_cmd("POWER_QUIET=1 " .. binDir .. "/power-profile.sh eco")
    hl.exec_cmd("easyeffects --service-mode --hide-window")
    hl.exec_cmd(binDir .. "/mako-fullscreen-sync.sh")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------
hl.env("SHELL", "/bin/zsh")
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
local p = io.popen("readlink -f /dev/dri/by-path/pci-0000:00:02.0-card 2>/dev/null")
local igpu = p and p:read("*l")
if p then p:close() end
if igpu and igpu ~= "" then hl.env("AQ_DRM_DEVICES", igpu) end
hl.env("__EGL_VENDOR_LIBRARY_FILENAMES", "/usr/share/glvnd/egl_vendor.d/50_mesa.json")

-----------------------
---- LOOK AND FEEL ----
-----------------------
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 7,
        border_size = 1,

        col = {
            active_border   = { colors = {"rgba(f6c177aa)", "rgba(f6c17722)"}, angle = 45 },
            inactive_border = "rgba(2e2e34aa)",
        },

        resize_on_border = false,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding       = 8,
        rounding_power = 2,

        active_opacity   = 0.90,
        inactive_opacity = 0.85,

        shadow = {
            enabled = false,
        },

        blur = {
            enabled           = true,
            size              = 5,
            passes            = 2,
            new_optimizations = true,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper    = 0,
        disable_hyprland_logo      = true,
        focus_on_activate          = false,
        initial_workspace_tracking = 2,
    },

    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },

    cursor = {
        zoom_factor = 1.0,
    },

    binds = {
        scroll_event_delay = 0,
    },
})

-- Snappy animations
hl.curve("snappy",   { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })
hl.curve("zoomEase", { type = "bezier", points = { {0.16, 1},   {0.3, 1} } })
hl.animation({ leaf = "windows",    enabled = true, speed = 3,   bezier = "snappy" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3,   bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3,   bezier = "snappy", style = "slidefade 20%" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 2.5, bezier = "zoomEase" })

---------------
---- INPUT ----
---------------
hl.config({
    input = {
        kb_layout          = "tr",
        numlock_by_default = true,
        follow_mouse       = 1,
        sensitivity        = 0,

        touchpad = {
            natural_scroll = true,
            tap_to_click   = true,
        },
    },
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

---------------------
---- KEYBINDINGS ----
---------------------
local mainMod = "SUPER"

hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))

-- Floating toggle (70% centered)
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd(binDir .. "/float-toggle.sh"))
hl.bind(mainMod .. " + F",     hl.dsp.window.fullscreen())

-- Clipboard history, power profile, caffeine, night light, stage 2 helpers
hl.bind(mainMod .. " + V",         hl.dsp.exec_cmd(binDir .. "/cliphist-rofi.sh"))
hl.bind(mainMod .. " + P",         hl.dsp.exec_cmd(binDir .. "/power-profile.sh cycle"))
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd(binDir .. "/caffeine-toggle.sh"))
hl.bind(mainMod .. " + G",         hl.dsp.exec_cmd([[sh -c 'pgrep -x hyprsunset >/dev/null && pkill -x hyprsunset || (hyprsunset -t 4500 &)']]))
hl.bind(mainMod .. " + W",         hl.dsp.exec_cmd(binDir .. "/wallpaper-rofi.sh"))
hl.bind(mainMod .. " + ALT + M",   hl.dsp.exec_cmd(binDir .. "/wayvibes-toggle.sh"))
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd(binDir .. "/scratchpad.sh"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd(binDir .. "/notif-menu.sh"))
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd("makoctl mode -t do-not-disturb && quickshell ipc call dnd sync"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd(binDir .. "/ocr.sh"))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd(binDir .. "/screen-record.sh"))
hl.bind(mainMod .. " + D",         hl.dsp.exec_cmd(binDir .. "/dict-rofi.sh"))
hl.bind(mainMod .. " + ALT + C",   hl.dsp.exec_cmd([[rofi -show calc -modi calc -no-show-match -no-sort -calc-command "echo -n '{result}' | wl-copy"]]))
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mainMod .. " + F4",        hl.dsp.exec_cmd(binDir .. "/power-menu.sh"))
hl.bind("switch:on:Lid Switch",    hl.dsp.exec_cmd("loginctl lock-session"), { locked = true })

-- Touchpad toggle (Fn key + SUPER + F9)
local touchpadEnabled = false
local function applyTouchpad(state)
    touchpadEnabled = state
    hl.device({ name = "elan0412:01-04f3:3162-touchpad", enabled = state })
    hl.device({ name = "etps/2-elantech-touchpad", enabled = state })
end

local function uptimeNow()
    local f = io.open("/proc/uptime", "r")
    if not f then return os.time() end
    local raw = f:read("*a")
    f:close()
    return tonumber(raw:match("^([%d%.]+)")) or os.time()
end

local lastTouchpadToggle = -1
local function setTouchpad(state)
    local now = uptimeNow()
    if lastTouchpadToggle >= 0 and (now - lastTouchpadToggle) < 0.35 then
        return
    end
    lastTouchpadToggle = now
    applyTouchpad(state)
    hl.exec_cmd("notify-send -h string:x-canonical-private-synchronous:touchpad 'touchpad' '" .. (state and "on" or "off") .. "'")
end

applyTouchpad(false)

hl.bind("XF86TouchpadToggle",             function() setTouchpad(not touchpadEnabled) end)
hl.bind("CTRL + SUPER + code:199",        function() setTouchpad(not touchpadEnabled) end)
hl.bind(mainMod .. " + F9",               function() setTouchpad(not touchpadEnabled) end)

-- Focus with arrow keys & Alt+Tab window switch
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.exec_cmd(binDir .. "/window-move.sh left"))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.exec_cmd(binDir .. "/window-move.sh right"))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.exec_cmd(binDir .. "/window-move.sh up"))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.exec_cmd(binDir .. "/window-move.sh down"))
hl.bind("ALT + Tab", hl.dsp.exec_cmd(binDir .. "/workspace-cycle.sh"))
hl.bind(mainMod .. " + ALT + left",  hl.dsp.exec_cmd(binDir .. "/workspace-swap.sh prev"))
hl.bind(mainMod .. " + ALT + right", hl.dsp.exec_cmd(binDir .. "/workspace-swap.sh next"))

-- Workspaces 1-10
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Cursor zoom with SUPER + wheel (analog multiplicative steps)
local zoomFactor = 1.0
local function scaleZoom(mult)
    zoomFactor = math.max(1.0, math.min(5.0, zoomFactor * mult))
    if zoomFactor < 1.03 then zoomFactor = 1.0 end
    hl.config({ cursor = { zoom_factor = zoomFactor } })
end

hl.bind(mainMod .. " + mouse_up",   function() scaleZoom(1.08) end, { repeating = true })
hl.bind(mainMod .. " + mouse_down", function() scaleZoom(1 / 1.08) end, { repeating = true })

-- Move/resize windows with mainMod + LMB/RMB
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Multimedia & brightness
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+ && quickshell ipc call osd brightness"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%- && quickshell ipc call osd brightness"), { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Screenshots via grim + slurp + wl-copy
local regionShot = [[sh -c 'geom=$(slurp) || exit 0; dir=~/Pictures/Screenshots; mkdir -p "$dir"; f="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"; grim -g "$geom" "$f" && wl-copy < "$f" && notify-send "screenshot" "saved & copied"']]
hl.bind("Print",                hl.dsp.exec_cmd(regionShot))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(regionShot))
hl.bind("SHIFT + Print",        hl.dsp.exec_cmd([[sh -c 'dir=~/Pictures/Screenshots; mkdir -p "$dir"; f="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"; grim "$f" && wl-copy < "$f" && notify-send "screenshot" "fullscreen saved"']]))

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize activatefocus",
})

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

-- Keep fullscreen, media viewers, and games opaque
hl.window_rule({
    name    = "opaque-fullscreen-media",
    match   = { fullscreen = true },
    opacity = "1.0 override 1.0 override",
})

for _, cls in ipairs({ "mpv", "io.github.celluloid_player.Celluloid", "imv" }) do
    hl.window_rule({
        name    = "opaque-" .. cls:gsub("[^%w_-]", "_"),
        match   = { class = cls },
        opacity = "1.0 override 1.0 override",
    })
end

for _, cls in ipairs({ "^steam_app_.*", "^cs2$", "^Minecraft.*" }) do
    hl.window_rule({
        name       = "game-fullscreen-" .. cls:gsub("[^%w_-]", "_"),
        match      = { class = cls },
        fullscreen = true,
        opacity    = "1.0 override 1.0 override",
    })
end

-- Load floating rules from ~/.config/hypr/floating-apps.txt
local floatListPath = os.getenv("HOME") .. "/.config/hypr/floating-apps.txt"
local floatFile = io.open(floatListPath, "r")
if floatFile then
    for line in floatFile:lines() do
        local cls = line:match("^%s*([^#%s][^#]*)")
        if cls then
            cls = cls:gsub("%s+$", "")
            hl.window_rule({
                name   = "float-" .. cls:gsub("[^%w_-]", "_"),
                match  = { class = cls },
                float  = true,
                size   = "(monitor_w*0.7) (monitor_h*0.7)",
                center = true,
            })
        end
    end
    floatFile:close()
end

-- Steam toast notifications override: keep small in bottom-right, never steal focus
hl.window_rule({
    name             = "steam-notifications",
    match            = { class = "steam", title = "^notificationtoasts.*" },
    float            = true,
    no_initial_focus = true,
    size             = "320 100",
    move             = "(monitor_w-340) (monitor_h-120)",
})
