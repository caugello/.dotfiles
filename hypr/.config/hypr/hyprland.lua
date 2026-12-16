-- Hyprland (Lua config) — matrix rice. Wiki: https://wiki.hypr.land/configuring/
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")

------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/configuring/core/monitors/
hl.monitor({
	output = "eDP-1",
	mode = "2880x1800@60",
	position = "0x0",
	scale = 2,
})

---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal = "kitty"
local fileManager = "kitty --class yazi --title yazi -o confirm_os_window_close=0 -e yazi"   -- yazi (yazi/), Matrix flavor

-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/configuring/core/autostart/

hl.on("hyprland.start", function()
	-- background: a still of the rain at native res (scripts/gen-matrix-video.py, STILL=1).
	-- static on purpose: a moving wallpaper makes Hyprland redo the blur behind every
	-- translucent window on every frame (old iGPU, 3440x1440). true = the video loop.
	local livingWallpaper = false
	if livingWallpaper then
		hl.exec_cmd("mpvpaper -f -p -s -o 'no-audio --loop --hwdec=no --panscan=1' ALL ~/.local/share/wallpapers/matrix-rain-loop.mp4 || swaybg -m fill -i ~/.config/hypr/wallpapers/macdora-crt.png")
	else
		hl.exec_cmd("f=~/.local/share/wallpapers/matrix-rain-still.png; [ -f $f ] || f=~/.config/hypr/wallpapers/macdora-crt.png; exec swaybg -m fill -i $f")
	end
	-- bar: matrix-bar (quickshell) — floating HUD bar, popovers, notification daemon + toasts.
	hl.exec_cmd("quickshell -d --config matrix-bar")
	-- launcher: matrix-launcher (quickshell) — resident, toggled via IPC on SUPER+D
	hl.exec_cmd("quickshell -d --config matrix-launcher")
	-- agent: matrix-agent (quickshell) — the OS agent's face; resident, toggled on SUPER+A
	hl.exec_cmd("quickshell -d --config matrix-agent")
	-- clipboard history daemon (read by matrix-bar's clipboard widget, SUPER+C)
	hl.exec_cmd("bash -c 'wl-paste --watch cliphist store' 2>/dev/null")
	-- notifications: matrix-bar is the daemon (bell + toasts).
	-- idle: warn 9:30 → lock 10:00 → screens off 11:00 (times in hypridle.conf)
	hl.exec_cmd("hypridle")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/configuring/core/environment-variables/

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
-- no GTK_THEME: when set (even empty) libadwaita ignores ~/.config/gtk-4.0/gtk.css.
-- The Matrix GTK theme comes from gsettings (gtk-theme = Matrix, set by bootstrap.sh).
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
-- nvim for anything Hyprland launches (yazi, git...): Fedora's /etc/profile.d says nano
hl.env("EDITOR", "nvim")
hl.env("VISUAL", "nvim")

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
		-- Red Hat palette: red #EE0000, deep red #A30000, black #151515, gray #383838
		gaps_in = 4,
		gaps_out = 10,

		border_size = 2,

		col = {
			active_border = { colors = { "rgba(00ff41ff)", "rgba(008f28ff)" }, angle = 45 },
			inactive_border = "rgba(0a3a1acc)",
		},

		-- Set to true to enable resizing windows by clicking and dragging on borders and gaps
		resize_on_border = false,

		-- Please see https://wiki.hypr.land/configuring/extra/tearing/ before you turn this on
		allow_tearing = false,

		layout = "dwindle",
	},

	decoration = {
		-- matrix rice: hard corners = terminal aesthetic
		rounding = 0,
		rounding_power = 2,

		-- MATRIX MODE: windows emit phosphor glow from their edges
		glow = {
			enabled = true,
			range = 12,
			render_power = 3,
			color = "rgba(00ff4166)",
			color_inactive = "rgba(008f2833)",
		},

		-- Change transparency of focused and unfocused windows
		active_opacity = 1.0,
		inactive_opacity = 0.94,
		dim_inactive = true,
		dim_strength = 0.06,

		shadow = {
			enabled = true,
			range = 18,
			render_power = 3,
			offset = "0 4",
			color = 0x99000000,
			color_inactive = 0x55000000,
		},

		blur = {
			enabled = true,
			size = 4,    -- light blur: the rain stays readable as streaks behind kitty (0.30)
			passes = 2,  -- and it is cheaper on the Haswell iGPU than 6 x 3,
			noise = 0.015,
			contrast = 1.0,
			brightness = 0.85,
			vibrancy = 0.1696,
			popups = true,
		},
	},

	animations = {
		enabled = true,
	},
})

-- Default curves and animations, see https://wiki.hypr.land/configuring/core/animations/
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

-- Default springs
hl.curve("easy", { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, spring = "easy", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 7, bezier = "quick" })

-- Ref https://wiki.hypr.land/configuring/core/rules/workspace-rules/
-- workspaces are dynamic: only show ones with windows (matrix-bar shows all; empty ones just idle)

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
		force_default_wallpaper = 0, -- Set to 0 or 1 to disable the anime mascot wallpapers
		disable_hyprland_logo = true, -- If true disables the random hyprland logo / anime girl background. :(
		disable_splash_rendering = true,
		background_color = 0xff151515,
		-- lets a fresh locker take over if matrix-lock ever dies while locked
		allow_session_lock_restore = true,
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
		kb_layout = "us",
		kb_variant = "",
		kb_model = "",
		kb_options = "",
		kb_rules = "",

		follow_mouse = 0,

		sensitivity = -0.15, -- -1.0 - 1.0, 0 means no modification.
		accel_profile = "flat",

		touchpad = {
			natural_scroll = false,
		},
	},
})

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
})

-- Example per-device config
-- See https://wiki.hypr.land/configuring/core/devices/ for more
hl.device({
	name = "epic-mouse-v1",
	sensitivity = -0.5,
})

---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- See https://wiki.hypr.land/configuring/core/binds/

-- Apps
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
-- app launcher: matrix-launcher (quickshell). Toggle via IPC so repeated
-- presses open/close the same resident instance instead of spawning new ones.
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("qs -c matrix-launcher ipc call matrix-launcher toggle"))
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd("qs -c matrix-launcher ipc call matrix-launcher toggle"))
-- OS agent (matrix-agent): local commands now, the model later
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("qs -c matrix-agent ipc call matrix-agent toggle"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
-- widgets
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("qs -c matrix-bar ipc call matrix-bar clipboard"))  -- clipboard history (matrix-bar)
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd("wofi --show run"))   -- emoji picker gone; run prompt instead
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("wofi --show run"))   -- control center gone; run prompt instead
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("qs -c matrix-bar ipc call matrix-bar toggle power"))   -- session menu (matrix-bar)

-- Window actions
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + O", hl.dsp.layout("togglesplit")) -- dwindle only

-- Session
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd("~/.config/quickshell/matrix-lock/lock.sh")) -- lock screen (falls back to hyprlock)
-- power key: open the session widget (power off needs a 2nd click) instead of
-- logind's instant poweroff. Needs HandlePowerKey=ignore in logind; long press still powers off.
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("qs -c matrix-bar ipc call matrix-bar toggle power"))
hl.bind(
	mainMod .. " + SHIFT + Escape",
	hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'")
)

-- Focus / move / resize: arrows or vim keys (H J K L)
local dirs = { left = "H", right = "L", up = "K", down = "J" }
local resizeStep = {
	left = { x = -40, y = 0 },
	right = { x = 40, y = 0 },
	up = { x = 0, y = -40 },
	down = { x = 0, y = 40 },
}
for dir, vimKey in pairs(dirs) do
	for _, key in ipairs({ dir, vimKey }) do
		hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ direction = dir }))
		hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
		hl.bind(
			mainMod .. " + CTRL + " .. key,
			hl.dsp.window.resize({ x = resizeStep[dir].x, y = resizeStep[dir].y, relative = true }),
			{ repeating = true }
		)
	end
end

-- Previous workspace, and Alt+Tab window cycling
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))
hl.bind("ALT + Tab", function()
	hl.dispatch(hl.dsp.window.cycle_next())
	hl.dispatch(hl.dsp.window.bring_to_top())
end)

-- Screenshots: saved to ~/Pictures/Screenshots, copied, then a matrix-bar toast
-- with Copy / Open / Folder / Delete, text only (matrix-bar/scripts/screenshot.sh)
local shotScript = "~/.config/quickshell/matrix-bar/scripts/screenshot.sh"
local shotArea = shotScript .. " area"
local shotFull = shotScript .. " full"
hl.bind("Print", hl.dsp.exec_cmd(shotArea))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(shotFull))
-- MacBook keyboards have no Print key
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(shotArea))
hl.bind(mainMod .. " + CTRL + P", hl.dsp.exec_cmd(shotFull))

-- Matrix rain toggle (the machine shows its work when asked nicely)
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("~/.config/hypr/scripts/matrix-rain.kitty toggle"))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
	local key = i % 10 -- 10 maps to key 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, repeating = true }
)
-- brightness goes through matrix-bar so its OSD shows; falls back to brightnessctl if the bar is down
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("qs -c matrix-bar ipc call matrix-bar brightness 5%+ || brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs -c matrix-bar ipc call matrix-bar brightness 5%- || brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
	-- Ignore maximize requests from all apps. You'll probably like this.
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
	-- Fix some dragging issues with XWayland
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

-- matrix-bar: frosted glass behind the HUD bar, popovers and toasts
hl.layer_rule({
	name = "matrix-bar-blur",
	match = { namespace = "^matrix-bar" },
	blur = true,
	ignore_alpha = 0.2,
})

-- Hyprland-run windowrule
hl.window_rule({
	name = "move-hyprland-run",
	match = { class = "hyprland-run" },

	move = "20 monitor_h-120",
	float = true,
})

-- matrix-launcher: floating, centered, always on top, no border/shadow glow issues
hl.window_rule({
	name = "matrix-launcher",
	match = { class = "org.quickshell", title = "matrix-launcher" },

	float = true,
	pin = true,
	center = true,
	size = "640 440",
	decorate = false,
	no_blur = true,
	stay_focused = true,
	no_initial_focus = false,
})

-- matrix-agent: same treatment as the launcher (size comes from the window)
hl.window_rule({
	name = "matrix-agent",
	match = { class = "org.quickshell", title = "matrix-agent" },

	float = true,
	opaque = true, -- no inactive_opacity: it opens from IPC, often without focus
	pin = true,
	center = true,
	decorate = false,
	no_blur = true,
	stay_focused = true,
	no_initial_focus = false,
})

local internal = "eDP-1" -- Verify your laptop display name via `hyprctl monitors`

-- Fallback rule for external monitors
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- ── lid / internal panel policy (event-driven; replaces lid-policy.service) ──
-- Rule: the lid decides.
--   lid open                          -> eDP-1 on (next to any external)
--   lid closed + external or AC       -> eDP-1 off, machine stays awake
--   lid closed + battery, no external -> leave it; logind suspends (HandleLidSwitch)
local function read_file(path)
	local f = io.open(path, "r")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local function lid_is_closed()
	local s = read_file("/proc/acpi/button/lid/LID0/state")
	return s ~= nil and s:find("closed") ~= nil
end

local function on_ac()
	for _, name in ipairs({ "ADP1", "ADP0", "AC", "ACAD" }) do
		local s = read_file("/sys/class/power_supply/" .. name .. "/online")
		if s then return s:match("1") ~= nil end
	end
	return true -- no adapter info: assume AC (never strand a closed laptop)
end

local function external_connected()
	-- a disabled eDP-1 still shows up in the list; only count enabled externals
	for _, m in pairs(hl.get_monitors()) do
		if m.name ~= internal and m.enabled then return true end
	end
	return false
end

-- force: re-assert the rule even if eDP-1 already looks right. Needed on config
-- (re)load: the reload drops the runtime rule and the fallback rule above would
-- re-enable eDP-1 (at scale 1) while it still reads as disabled at eval time.
-- closed: lid state from the switch event (nil = read /proc).
local function apply_lid(force, closed)
	local edp = hl.get_monitor(internal)
	if not edp then return end
	if closed == nil then closed = lid_is_closed() end
	local want_off = closed and (external_connected() or on_ac())
	if want_off then
		if force or edp.enabled then hl.monitor({ output = internal, disabled = true }) end
	else
		if force or not edp.enabled then
			hl.monitor({ output = internal, disabled = false, mode = "preferred", position = "auto", scale = 2 })
		end
	end
end

-- startup / every config reload
apply_lid(true)

-- lid switch events straight from Hyprland (no polling)
hl.bind("switch:on:Lid Switch", function() apply_lid(false, true) end, { locked = true })
hl.bind("switch:off:Lid Switch", function() apply_lid(false, false) end, { locked = true })

-- external plugged / unplugged
hl.on("monitor.added", function() apply_lid(false) end)
hl.on("monitor.removed", function() apply_lid(false) end)
