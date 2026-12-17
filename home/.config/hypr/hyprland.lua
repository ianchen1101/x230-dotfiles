-- Hyprland configuration (Lua) — https://wiki.hypr.land/configuring/

-- DMS_STARTUP_BEGIN
hl.on("hyprland.start", function()
	hl.exec_cmd("dbus-update-activation-environment --systemd --all")
	if not os.getenv("HYPRLAND_NO_SD_TARGET") then
		hl.exec_cmd("systemctl --user start hyprland-session.target")
	end
end)
-- DMS_STARTUP_END

hl.config({
	input = {
		-- empty inherits XKB_DEFAULT_LAYOUT (libxkbcommon), falls back to "us"
		kb_layout = "",
		numlock_by_default = true,
		follow_mouse = 0,
		-- dms/input.lua is required later and wins per key
		touchpad = {
			tap_to_click = true,
			natural_scroll = true,
		},
	},
	general = {
		gaps_in = 5,
		gaps_out = 5,
		border_size = 2,
		layout = "dwindle",
	},
	decoration = {
		rounding = 12,
		active_opacity = 1.0,
		inactive_opacity = 1.0,
		shadow = {
			enabled = true,
			range = 30,
			render_power = 4,
			offset = "0 5",
			color = "rgba(00000070)",
		},
	},
	misc = {
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
	},
	dwindle = {
		preserve_split = true,
	},
	master = {
		mfact = 0.5,
	},
})

hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "default" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 3, bezier = "default" })

hl.window_rule({ match = { class = "^(org\\.wezfurlong\\.wezterm)$" }, tile = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.)" }, rounding = 12 })
hl.window_rule({ match = { class = "^(gnome-control-center)$" }, tile = true })
hl.window_rule({ match = { class = "^(pavucontrol)$" }, tile = true })
hl.window_rule({ match = { class = "^(nm-connection-editor)$" }, tile = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.Calculator)$" }, float = true })
hl.window_rule({ match = { class = "^(gnome-calculator)$" }, float = true })
hl.window_rule({ match = { class = "^(galculator)$" }, float = true })
hl.window_rule({ match = { class = "^(blueman-manager)$" }, float = true })
hl.window_rule({ match = { class = "^(xdg-desktop-portal)$" }, float = true })
hl.window_rule({
	match = { class = "^(steam)$", title = "^(notificationtoasts)" },
	no_initial_focus = true,
	pin = true,
})
hl.window_rule({
	match = { class = "^(firefox)$", title = "^(Picture-in-Picture)$" },
	float = true,
})
hl.window_rule({ match = { class = "^(zoom)$" }, float = true })
hl.layer_rule({ match = { namespace = "^(quickshell)$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^dms:.*" }, no_anim = true })

require("dms.colors")
require("dms.outputs")
require("dms.layout")
require("dms.cursor")
require("dms.input")
require("dms.binds")
require("dms.binds-user")
require("dms.windowrules")

-- USER_ADDITIONS_BEGIN (added by hand; keep when re-running dms setup)
-- Fcitx5 input method (Ctrl+Space switches English / Zhuyin)
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("SDL_IM_MODULE", "fcitx")
hl.on("hyprland.start", function()
	hl.exec_cmd("fcitx5 -d")
	-- Thunar in the background: opens faster and auto-mounts / opens USB drives when plugged in (thunar-volman)
	hl.exec_cmd("thunar --daemon")
end)

-- Scrolling layout: windows sit side by side on an endless strip.
-- 3-finger swipe left/right (or Super + mouse wheel) scrolls it; 3-finger swipe up/down switches workspace.
hl.config({
	general = { layout = "scrolling" },
	scrolling = {
		column_width = 0.75,
		explicit_column_widths = "0.5, 0.75, 1.0",
		fullscreen_on_one_column = true,
	},
})
-- Never move the mouse pointer when a window gets focus (Dock click, restore, shortcuts)
hl.config({ cursor = { no_warps = true } })
-- Apps may not maximize themselves (otherwise every new window fills the screen); the green dot / Super+F still maximize
hl.window_rule({ name = "suppress-maximize-events", match = { class = ".*" }, suppress_event = "maximize" })
-- Wi-Fi login page (school / café Wi-Fi): ~/.local/bin/claude-captive-portal opens it as a Chrome --app window,
-- whose class is chrome-<address>-Default (installed web apps are chrome-<id>-Default, without "__").
-- Shown like a phone's login pop-up: floating, centred, a comfortable size.
hl.window_rule({
	name = "wifi-login-page",
	match = { class = "^chrome-.*__.*-Default$" },
	float = true,
	size = "960 600",
	center = true,
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "unset" })
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move" })
hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })

-- Minimize / restore like Windows.
-- Hidden windows live on the special workspace "minimized". Its own small layout keeps every window at the
-- size it had and parks it just below the screen, so hiding/restoring never resizes the app (big apps such as
-- Chrome stutter when they must redraw at a new size) and a restore slides the window up from the Dock.
local MINIMIZED_WS = "special:minimized"
local minimized_widths = {} -- window address -> column width it had before hiding

local function addr_of(w)
	local a = tostring(w.address)
	if a:sub(1, 2) ~= "0x" then
		a = "0x" .. a
	end
	return a
end

local function find_window(address)
	address = tostring(address)
	if address:sub(1, 2) ~= "0x" then
		address = "0x" .. address
	end
	for _, w in ipairs(hl.get_windows()) do
		if addr_of(w) == address then
			return w
		end
	end
	return nil
end

local function is_special(ws)
	return ws ~= nil and ws.name ~= nil and ws.name:sub(1, 8) == "special:"
end

local minimized_sizes = {} -- window address -> { w, h } window size before hiding

-- A box handed to place() loses the gaps, border and title bar; add them back so the window keeps its size
local function box_for_size(s)
	local gi = hl.get_config("general:gaps_in") or {}
	local bs = hl.get_config("general:border_size") or 0
	local ok, bar = pcall(hl.get_config, "plugin:hyprbars:bar_height")
	bar = (ok and type(bar) == "number") and bar or 0
	return s.w + (gi.left or 0) + (gi.right or 0) + 2 * bs, s.h + (gi.top or 0) + (gi.bottom or 0) + 2 * bs + bar
end

hl.layout.register("minimized", {
	recalculate = function(ctx)
		local a = ctx.area
		for _, t in ipairs(ctx.targets) do
			local win = t.window
			local s = win and minimized_sizes[addr_of(win)]
			local w, h = t.box.w, t.box.h
			if s then
				w, h = box_for_size(s)
			end
			t:place({ x = a.x + math.floor((a.w - w) / 2), y = a.y + a.h + 80, w = w, h = h })
		end
	end,
})
hl.workspace_rule({ workspace = MINIMIZED_WS, layout = "lua:minimized" })

local function hide_window(w)
	if not w or is_special(w.workspace) then
		return
	end
	if claude_focus_window_hidden then -- F11 focus mode ends when its window is hidden (below)
		claude_focus_window_hidden(w)
	end
	local col = not w.floating and w.layout and w.layout.column
	minimized_widths[addr_of(w)] = col and col.width or nil
	local size = w.size
	minimized_sizes[addr_of(w)] = size and { w = size.x or size[1], h = size.y or size[2] } or nil
	hl.dispatch(hl.dsp.window.move({ workspace = MINIMIZED_WS, window = "address:" .. addr_of(w), follow = false }))
end

local function restore_window(w)
	if not w then
		return
	end
	local target = hl.get_active_workspace()
	if not target or is_special(target) then
		return
	end
	local a = addr_of(w)
	local sel = "address:" .. a
	hl.dispatch(hl.dsp.window.move({ workspace = tostring(target.id), window = sel, follow = false }))
	hl.dispatch(hl.dsp.focus({ window = sel }))
	local width = minimized_widths[a]
	minimized_widths[a] = nil
	minimized_sizes[a] = nil
	local now = width and find_window(a)
	local col = now and now.layout and now.layout.column
	if col and col.width and math.abs(col.width - width) > 0.005 then
		hl.dispatch(hl.dsp.layout(string.format("colresize %.4f", width)))
	end
end

-- Called with "hyprctl dispatch" by the title-bar minimize button and by the (patched) Dux Shell Dock
function claude_minimize()
	hide_window(hl.get_active_window())
	return function() end
end
function claude_restore(address)
	restore_window(find_window(address))
	return function() end
end

-- Dock minimize requests: a click on the app that is already in front, or "Minimize" in its menu
hl.on("window.minimize", function(w, minimized)
	if minimized then
		hide_window(w)
	end
end)
-- Fallback: anything else that focuses a hidden window (e.g. a notification) brings it back here
hl.on("window.active", function(w)
	if w and w.workspace and w.workspace.name == MINIMIZED_WS then
		restore_window(w)
	end
end)

-- Smoother animations (curves from Hyprland's own default config): windows pop in/out,
-- moves glide with an ease-out, workspaces slide vertically like the 3-finger up/down swipe
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
local WINDOW_ANIMATIONS = {
	{ leaf = "border", speed = 5.39, bezier = "easeOutQuint" },
	{ leaf = "windows", speed = 4.79, bezier = "easeOutQuint" },
	{ leaf = "windowsIn", speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" },
	{ leaf = "windowsOut", speed = 1.49, bezier = "linear", style = "popin 87%" },
	{ leaf = "windowsMove", speed = 4.79, bezier = "easeOutQuint" },
	{ leaf = "fadeIn", speed = 1.73, bezier = "almostLinear" },
	{ leaf = "fadeOut", speed = 1.46, bezier = "almostLinear" },
	{ leaf = "fade", speed = 3.03, bezier = "quick" },
	{ leaf = "workspaces", speed = 3.5, bezier = "easeOutQuint", style = "slidevert" },
	{ leaf = "specialWorkspace", speed = 2, bezier = "quick", style = "fade" },
}
-- speed is the duration in tenths of a second; light mode (below) shortens them all by one factor
local function set_window_animations(duration_factor)
	for _, a in ipairs(WINDOW_ANIMATIONS) do
		hl.animation({ leaf = a.leaf, enabled = true, speed = a.speed * duration_factor, bezier = a.bezier, style = a.style })
	end
end
set_window_animations(1)
-- Triple buffering when needed ("improves FPS on underpowered devices")
hl.config({ render = { new_render_scheduling = true } })

-- Title bar buttons like Windows: line = minimize, square = maximize, X = close (hyprbars plugin).
-- Built from hyprwm/hyprland-plugins in ~/src; after a Hyprland update rebuild it (see ~/src/README-claude.txt).
-- If the plugin is missing or does not match Hyprland, the desktop still works, just without title bars.
local hyprbars_so = os.getenv("HOME") .. "/.local/share/hyprland-plugins/hyprbars.so"
local hyprbars_file = io.open(hyprbars_so, "r")
if hyprbars_file then
	hyprbars_file:close()
	local loaded = pcall(hl.plugin.load, hyprbars_so)
	if loaded and hl.plugin.hyprbars then
		hl.config({
			plugin = {
				hyprbars = {
					bar_height = 26,
					bar_color = "rgb(1d1b20)",
					["col.text"] = "rgb(e6e0e9)",
					bar_text_size = 10,
					bar_text_font = "Sans",
					bar_text_align = "left",
					bar_buttons_alignment = "right",
					bar_part_of_window = true,
					bar_precedence_over_border = true,
					bar_padding = 10,
					bar_button_padding = 14,
					icon_on_hover = false,
					on_double_click = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
				},
			},
		})
		-- plain light icons on a transparent background (no coloured circles);
		-- right-aligned buttons are placed from the right edge, so add them right-to-left
		local function add_bar_button(icon, action)
			hl.plugin.hyprbars.add_button({ bg_color = "rgba(00000000)", fg_color = "rgb(e6e0e9)", size = 18, icon = icon, action = action })
		end
		add_bar_button("", [[hyprctl dispatch 'hl.dsp.window.close()']])
		add_bar_button("", [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']])
		add_bar_button("", [[hyprctl dispatch 'claude_minimize()']])
	end
end

-- Resize by dragging a window's left/right edge; on release the width snaps to 1/2, 3/4 or the full screen
hl.config({ general = { resize_on_border = true, extend_border_grab_area = 12, hover_icon_on_border = true } })
local SNAP_WIDTHS = { 0.5, 0.75, 1.0 }
local function snapped_width(w)
	local col = w and not w.floating and w.layout and w.layout.column
	local cur = col and col.width
	if not cur then
		return nil
	end
	local best = SNAP_WIDTHS[1]
	for _, s in ipairs(SNAP_WIDTHS) do
		if math.abs(s - cur) < math.abs(best - cur) then
			best = s
		end
	end
	if math.abs(best - cur) < 0.01 then
		return nil
	end
	return best
end
local function snap_active_column()
	local target = snapped_width(hl.get_active_window())
	if target then
		hl.dispatch(hl.dsp.layout(string.format("colresize %.3f", target)))
	end
end
local function snap_after_release()
	hl.timer(snap_active_column, { timeout = 60, type = "oneshot" })
end
hl.bind("mouse:272", snap_after_release, { release = true, non_consuming = true, ignore_mods = true })
hl.bind("mouse:273", snap_after_release, { release = true, non_consuming = true, ignore_mods = true })
-- DMS Settings window: tiled in the scrolling layout like other apps (dms makes all its own
-- windows float; this rule comes after dms/windowrules.lua so it wins). dms-ui-patch hides its
-- own title bar, hyprbars draws the usual one.
hl.window_rule({ match = { class = "^dev[.]duxlabs[.]shell$", title = "^(Settings|設定|设置)$" }, tile = true })

-- F11 focus mode (user request 2026-12-08): F11 on a window hides the top bar and the Dock and maximizes
-- that window, keeping its white border and the gaps around it; F11 again brings everything back.
-- With no window in front F11 does nothing. Closing or minimizing that window ends focus mode by itself,
-- so the bar and Dock never stay hidden. The bar/Dock part is the "focusmode" IPC added by dms-ui-patch
-- (runtime only: a dms restart always shows them).
-- Smoothness: the shell first lets dms hide/show the bar and Dock, then maximizes/unmaximizes the window
-- (entering: 60 ms later, once the space is free; leaving: once the rebuilt bar is on screen), so each bar
-- pushes the window as it slides in. The top bar slides with Hyprland's layer animation (rule below), the
-- Dock with its own.
local focus_mode = { on = false, address = nil }

function claude_focus_apply(address, on)
	if address ~= "" and find_window(address) then
		hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = on and "set" or "unset", window = "address:" .. address }))
	end
	return function() end
end

local function focus_mode_set(on, address)
	focus_mode.on = on
	focus_mode.address = on and address or nil
	-- the steps and their timing live in ~/.local/bin/claude-focus-mode (one run at a time)
	hl.exec_cmd(string.format("%s/.local/bin/claude-focus-mode %s %s", os.getenv("HOME"), on and "on" or "off", address or ""))
end

local function focus_mode_toggle()
	if focus_mode.on then
		focus_mode_set(false, focus_mode.address)
		return
	end
	local w = hl.get_active_window()
	if not w or is_special(w.workspace) then
		return
	end
	focus_mode_set(true, addr_of(w))
end

function claude_focus_window_hidden(w)
	if focus_mode.on and w and addr_of(w) == focus_mode.address then
		focus_mode_set(false, focus_mode.address)
	end
end

-- also callable as: hyprctl dispatch 'claude_focus_toggle()'
function claude_focus_toggle()
	focus_mode_toggle()
	return function() end
end

hl.bind("F11", focus_mode_toggle)
hl.on("window.close", claude_focus_window_hidden)
-- the top bar is closed and rebuilt (dms-ui-patch 8), and Hyprland slides its layer up / down from the top
-- (dms turns animations off for all its layers); the Dock stays and slides with its own animation
-- The bar's layer is 640 px tall but only its top 42 px are drawn, so a plain ease-out slide happens almost
-- all off screen and the bar seems to pop in. These curves rush the empty part and spend the time on the
-- last / first 42 px, so the visible bar really glides down (in) and up (out).
hl.curve("claudeBarIn", { type = "bezier", points = { { 0, 0.95 }, { 0.3, 1 } } })
hl.curve("claudeBarOut", { type = "bezier", points = { { 0.7, 0 }, { 1, 0.05 } } })
hl.layer_rule({ match = { namespace = "^dms:dankisland$" }, no_anim = false, animation = "slide top" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 5, bezier = "claudeBarIn", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 3, bezier = "claudeBarOut", style = "slide" })
-- a config reload forgets focus mode, so make sure the bar and Dock are back
hl.exec_cmd("dms ipc call focusmode off")

-- One look per power profile of the battery menu (user requests 2026-12-09 and 2026-12-10), so the
-- desktop stays smooth on the HD 4000 (most needed with an external 1080p monitor):
--   Power Saver: light mode = no blur (Hyprland's own and the blur DMS asks for behind the bar, Dock,
--                popups and desktop widgets), short window shadows, quicker animations (fewer frames)
--   Balanced:    full effects like Performance, but the same quicker animations as Power Saver
--   Performance: full effects, normal animations
-- ~/.local/bin/claude-power-saver watches the profile and calls this; it also runs on every config load,
-- since a reload brings the Performance look back. The same script, with patch 14 of
-- ~/.local/bin/dms-ui-patch, runs the backlight at 0.7x of the brightness slider in Power Saver
-- (DIM_PERCENT there), and raises the GPU's lowest clock in Performance only (GPU_MIN_MHZ there).
local LOOKS = {
	["performance"] = { blur = true, shadow_range = 30, anim_duration = 1 }, -- same values as set above
	["balanced"] = { blur = true, shadow_range = 30, anim_duration = 0.6 },
	["power-saver"] = { blur = false, shadow_range = 10, anim_duration = 0.6 },
}
function claude_power_look(profile)
	local look = LOOKS[profile] or LOOKS["performance"]
	hl.config({ decoration = { blur = { enabled = look.blur }, shadow = { range = look.shadow_range } } })
	set_window_animations(look.anim_duration)
	return function() end
end
hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/claude-power-saver")

-- Dialogs stay on screen (user request 2026-12-11: Qt Creator's "Open Project" dialog opened as big as the
-- screen, its title bar went under the top bar and it could not be dragged back). When a floating window
-- opens and does not fit, it is shrunk and moved so that it, title bar included, stays inside the window
-- it belongs to (the app you are using: a tiled window of the same program, or for the file picker portal
-- the tiled window you used last), and never under the top bar or the Dock. A parent smaller than
-- FIT_MIN_W x FIT_MIN_H is too cramped, so then the free screen area is the limit. Dialogs that already fit
-- are left alone. X11 (XWayland) windows only get the free-screen limit, and only when they are bigger than
-- it, so Steam's own menus and pop-ups keep the places Steam gives them. Runs when the window opens and
-- once more 0.2 s later (some apps set their size just after opening); windows moved later are not touched.
local FIT_MIN_W, FIT_MIN_H = 560, 400

local function fit_frame(w, bar, bs) -- the window's box on screen, border and title bar included
	local at, size = w.at or {}, w.size or {}
	return { x = (at.x or 0) - bs, y = (at.y or 0) - bs - bar, w = (size.x or 0) + 2 * bs, h = (size.y or 0) + 2 * bs + bar }
end

local function fit_free_area(m) -- the monitor minus the top bar, the Dock and the outer gaps
	local r = type(m.reserved) == "table" and m.reserved or {}
	local g = hl.get_config("general:gaps_out") or {}
	local scale = (m.scale and m.scale > 0) and m.scale or 1
	local left, top = (r.left or 0) + (g.left or 0), (r.top or 0) + (g.top or 0)
	local right, bottom = (r.right or 0) + (g.right or 0), (r.bottom or 0) + (g.bottom or 0)
	return {
		x = m.x + left,
		y = m.y + top,
		w = math.floor(m.width / scale) - left - right,
		h = math.floor(m.height / scale) - top - bottom,
	}
end

local function fit_intersect(a, b)
	local x1, y1 = math.max(a.x, b.x), math.max(a.y, b.y)
	local x2, y2 = math.min(a.x + a.w, b.x + b.w), math.min(a.y + a.h, b.y + b.h)
	if x2 <= x1 or y2 <= y1 then
		return nil
	end
	return { x = x1, y = y1, w = x2 - x1, h = y2 - y1 }
end

local function fit_parent(w)
	local me, ws = addr_of(w), w.workspace and w.workspace.id
	local same_app, last_used
	for _, o in ipairs(hl.get_windows()) do
		if addr_of(o) ~= me and not o.floating and o.mapped and o.workspace and o.workspace.id == ws then
			if o.pid == w.pid and (not same_app or o.focus_history_id < same_app.focus_history_id) then
				same_app = o
			end
			if not last_used or o.focus_history_id < last_used.focus_history_id then
				last_used = o
			end
		end
	end
	if same_app then
		return same_app
	end
	if (w.class or ""):match("^xdg%-desktop%-portal") then
		return last_used
	end
	return nil
end

local function fit_floating(w)
	if not w or not w.floating or not w.mapped or (w.fullscreen or 0) ~= 0 or is_special(w.workspace) or not w.monitor then
		return
	end
	local ok, bar = pcall(hl.get_config, "plugin:hyprbars:bar_height")
	bar = (ok and type(bar) == "number") and bar or 0
	local bs = hl.get_config("general:border_size") or 0
	local box = fit_free_area(w.monitor)
	local f = fit_frame(w, bar, bs)
	if w.xwayland then
		if f.w <= box.w and f.h <= box.h then
			return
		end
	else
		local p = fit_parent(w)
		local pb = p and fit_intersect(fit_frame(p, bar, bs), box)
		if pb and pb.w >= FIT_MIN_W and pb.h >= FIT_MIN_H then
			box = pb
		end
	end
	if f.x >= box.x and f.y >= box.y and f.x + f.w <= box.x + box.w and f.y + f.h <= box.y + box.h then
		return -- already fits
	end
	local nw, nh = math.min(f.w, box.w), math.min(f.h, box.h)
	local nx, ny
	if nw < f.w or nh < f.h then -- too big: shrink and centre
		nx, ny = box.x + math.floor((box.w - nw) / 2), box.y + math.floor((box.h - nh) / 2)
	else -- sticks out: push it inside
		nx = math.max(box.x, math.min(f.x, box.x + box.w - nw))
		ny = math.max(box.y, math.min(f.y, box.y + box.h - nh))
	end
	local sel = "address:" .. addr_of(w)
	if nw < f.w or nh < f.h then
		hl.dispatch(hl.dsp.window.resize({ x = nw - 2 * bs, y = nh - 2 * bs - bar, window = sel }))
	end
	hl.dispatch(hl.dsp.window.move({ x = nx + bs, y = ny + bs + bar, window = sel }))
end

hl.on("window.open", function(w)
	if not w or not w.floating then
		return
	end
	local a = addr_of(w)
	fit_floating(w)
	hl.timer(function()
		fit_floating(find_window(a))
	end, { timeout = 200, type = "oneshot" })
end)

-- Caps Lock state for the top bar (user request 2026-12-11): the input-method pill shows a Caps symbol
-- next to "EN", and the bar's island pops "Caps lock On/Off" like the volume. Writes 1 or 0 to
-- $XDG_RUNTIME_DIR/claude-capslock (tmpfs) whenever Caps Lock changes; Dux Shell (dms-ui-patch 17,
-- DMSService.capsLockState) and ~/.config/dms/plugins/ImeIndicator watch that file.
-- xkb changes the state just after the key event (locks on press, unlocks on release), so it is read
-- a moment later. Keyboards keep their own state; only real keyboards have a Caps key, so "any keyboard
-- has Caps on" is what the LED shows (the "main" keyboard can be the ThinkPad extra buttons).
local CAPS_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/run/user/1000") .. "/claude-capslock"
local caps_written = nil
local function caps_sync()
	local on = false
	for _, d in ipairs(hl.get_devices() or {}) do
		if d.caps_lock then on = true end
	end
	local v = on and "1" or "0"
	if v == caps_written then return end
	local f = io.open(CAPS_FILE, "w")
	if not f then return end
	f:write(v, "\n")
	f:close()
	caps_written = v
end
hl.on("input.keyboard.key", function(code)
	if code == 66 then -- xkb keycode of Caps Lock (evdev 58 + 8)
		hl.timer(caps_sync, { timeout = 15, type = "oneshot" })
	end
end)
-- safety net for anything that changes Caps without a key event: one cheap check, writes only on change
hl.timer(caps_sync, { timeout = 2000, type = "repeat" })
caps_sync()

-- Multiple displays (user request 2026-12-17): "extend" (the usual: each screen is its own desktop) or
-- "mirror" (every other screen shows the same picture as the laptop screen, like Windows "Duplicate").
-- Picked in Settings > Displays (dms-ui-patch 19), which runs ~/.local/bin/claude-display-mode; the
-- choice is kept in ~/.local/state/claude-display-mode and also covers screens plugged in later.
-- An external screen keeps the resolution Settings gave it; Hyprland scales the laptop picture to fit
-- (black bars only where the shapes differ). The laptop screen is the LVDS / eDP one; when it is off,
-- mirror mode has nothing to copy and the screens stay extended.
-- Back to extend is a config reload, so the layout DMS saved (dms/outputs.lua) comes back exactly.
local DISPLAY_MODE_FILE = os.getenv("HOME") .. "/.local/state/claude-display-mode"

local function display_mode()
	local f = io.open(DISPLAY_MODE_FILE, "r")
	if not f then return "extend" end
	local v = f:read("l") or ""
	f:close()
	return v:match("^%s*mirror") and "mirror" or "extend"
end

local function is_laptop_screen(m)
	local n = m.name or ""
	return n:match("^LVDS") or n:match("^eDP") or n:match("^DSI")
end

local function apply_display_mode()
	if display_mode() ~= "mirror" then return end
	-- { all = true } also lists screens that already mirror; without it a reload would drop their rule
	local ok, monitors = pcall(hl.get_monitors, { all = true })
	if not ok or not monitors then monitors = hl.get_monitors() or {} end
	local laptop
	for _, m in ipairs(monitors) do
		if is_laptop_screen(m) and m.enabled ~= false and not m.is_mirror then laptop = m.name end
	end
	if not laptop then return end
	for _, m in ipairs(monitors) do
		if not is_laptop_screen(m) and m.enabled ~= false and (m.width or 0) > 0 then
			hl.monitor({
				output = m.name,
				mode = string.format("%dx%d@%.3f", m.width, m.height, m.refresh_rate or 60),
				position = "auto",
				scale = m.scale or 1,
				mirror = laptop,
			})
		end
	end
end
-- Extend mode: a screen that sits mostly on top of the laptop screen (Settings saved the layout while
-- mirroring, when both screens are at the same spot) goes to the laptop's right instead
local function overlap_len(a0, a1, b0, b1)
	return math.max(0, math.min(a1, b1) - math.max(a0, b0))
end
local function unstack_screens()
	if display_mode() == "mirror" then return end
	local monitors = hl.get_monitors() or {}
	local laptop
	for _, m in ipairs(monitors) do
		if is_laptop_screen(m) then laptop = m end
	end
	if not laptop then return end
	local lw, lh = laptop.width / (laptop.scale or 1), laptop.height / (laptop.scale or 1)
	for _, m in ipairs(monitors) do
		if not is_laptop_screen(m) then
			local w, h = m.width / (m.scale or 1), m.height / (m.scale or 1)
			local ox = overlap_len(m.x, m.x + w, laptop.x, laptop.x + lw)
			local oy = overlap_len(m.y, m.y + h, laptop.y, laptop.y + lh)
			if ox > math.min(w, lw) / 2 and oy > math.min(h, lh) / 2 then
				hl.monitor({
					output = m.name,
					mode = string.format("%dx%d@%.3f", m.width, m.height, m.refresh_rate or 60),
					position = string.format("%dx%d", math.floor(laptop.x + lw + 0.5), m.y),
					scale = m.scale or 1,
				})
			end
		end
	end
end

hl.on("monitor.added", function()
	hl.timer(function()
		apply_display_mode()
		unstack_screens()
	end, { timeout = 300, type = "oneshot" })
end)
apply_display_mode()
hl.timer(unstack_screens, { timeout = 500, type = "oneshot" })

-- USER_ADDITIONS_END
