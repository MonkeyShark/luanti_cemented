-- Cemented main menu: full-screen menu that replaces the engine's tabbed one.
-- SPDX-License-Identifier: LGPL-2.1-or-later
--
-- The stock tabs and dialogs are left in place so that rebasing on the upstream
-- engine stays easy. builtin/mainmenu/init.lua hands over to
-- cemented_menu.start(), and this code only uses the parts that make sense for
-- a single game: no game bar, no ContentDB, no public server list.

local path = core.get_mainmenu_path() .. DIR_DELIM .. "cemented" .. DIR_DELIM
dofile(path .. "theme.lua")
dofile(path .. "worlds.lua")
dofile(path .. "screen_play.lua")
dofile(path .. "screen_mods.lua")
dofile(path .. "screen_multiplayer.lua")
dofile(path .. "screen_credits.lua")

local cm = cemented_menu

--------------------------------------------------------------------------------
-- Screens
--------------------------------------------------------------------------------

function cm.set_screen(name)
	local state = cm.state
	state.screen = name
	local screen = cm.screens[name]
	if screen and screen.on_enter then
		screen.on_enter(state)
	end
end

cm.screens.quit = {
	formspec = function(layout)
		local fs, _, h = cm.panel(layout, fgettext("Quit"))
		return table.concat({
			fs,
			cm.text(0, 0.1, 12, 1, core.hypertext_escape(
					fgettext_ne("Are you sure you want to quit?"))),
			cm.button(0, h - 0.9, 3.5, 0.9, "cm_quit_yes", fgettext("Quit"), "primary"),
			cm.button(3.75, h - 0.9, 3.5, 0.9, "cm_quit_no", fgettext("Cancel")),
			"container_end[]",
		})
	end,

	handle = function(_, fields)
		if fields.cm_quit_yes then
			core.close()
			return true
		end
		if fields.cm_quit_no then
			cm.set_screen("home")
			return true
		end
	end,
}

-- Shown instead of everything else if the game data can't be found.
cm.screens.missing = {
	formspec = function(layout)
		local fs, w = cm.panel(layout, "Cemented")
		return fs .. cm.text(0, 0.1, w, 2, core.hypertext_escape(fgettext_ne(
				"The game data could not be found. Please reinstall or verify the game files."))) ..
				"container_end[]"
	end,
}

--------------------------------------------------------------------------------
-- The vertical menu
--------------------------------------------------------------------------------

local function get_menu_entries()
	local entries = {}
	local function add(id, label, on_click)
		entries[#entries + 1] = { id = id, label = label:upper(), on_click = on_click }
	end

	if not cm.game then
		add("quit", fgettext("Quit"), function() core.close() end)
		return entries
	end

	if cm.get_last_world() then
		add("continue", fgettext("Continue"), function()
			cm.start_world(cm.get_last_world())
		end)
	end
	add("new_world", fgettext("New World"), function() cm.set_screen("new_world") end)
	add("load", fgettext("Load World"), function() cm.set_screen("load") end)
	add("multiplayer", fgettext("Multiplayer"), function() cm.set_screen("multiplayer") end)
	add("mods", fgettext("Mods"), function() cm.set_screen("mods") end)
	add("settings", fgettext("Settings"), function(this)
		cm.open_dialog(this, cm.skin(create_settings_dlg()))
	end)
	add("credits", fgettext("Credits"), function() cm.set_screen("credits") end)
	add("quit", fgettext("Quit"), function() cm.set_screen("quit") end)
	return entries
end

local function menu_formspec(layout, state)
	local c = cm.colors
	local entries = get_menu_entries()
	local m = layout.menu
	local item_h = math.min(0.86, m.h / #entries)
	local top = layout.H - 1.0 - item_h * #entries
	local y = top

	local hover = cm.art("ui_menu_hover.png")
	local t = {}
	for _, entry in ipairs(entries) do
		local name = "cm_menu_" .. entry.id
		local active = state.screen == entry.id
		t[#t + 1] = table.concat({
			"style[", name, ";border=false;font=bold;font_size=*1.7;halign=left;padding=16,0,0,0;",
				"textcolor=", active and c.accent or c.text, ";",
				"bgimg=", active and hover or "", "]",
			"style[", name, ":hover;textcolor=", active and c.accent or "#ffffff", ";bgimg=", hover, "]",
			"style[", name, ":focused;textcolor=", active and c.accent or "#ffffff", ";bgimg=", hover, "]",
			"style[", name, ":pressed;textcolor=", c.accent, ";bgimg=", hover, "]",
			("button[%f,%f;%f,%f;%s;%s]"):format(m.x, y, m.w, item_h, name, entry.label),
		})
		y = y + item_h
	end

	-- Otherwise the last element on the form gets the keyboard focus
	if state.screen == "home" then
		t[#t + 1] = "set_focus[cm_menu_" .. entries[1].id .. ";true]"
	end

	-- Says which world "Continue" means
	local last_world = cm.game and cm.get_last_world()
	if last_world then
		t[#t + 1] = ("style_type[label;textcolor=%s]label[%f,%f;%s]"):format(c.muted, m.x + 0.3, top - 0.25,
				cm.esc(fgettext_ne("Last played: $1", last_world.name)))
	end
	return table.concat(t)
end

--------------------------------------------------------------------------------
-- Main dialog
--------------------------------------------------------------------------------

local function get_formspec()
	local layout = cm.get_layout()
	local W, H = layout.W, layout.H
	local state = cm.state
	local logo = layout.logo

	local t = {
		"formspec_version[10]",
		("size[%f,%f]"):format(W, H),
		"position[0.5,0.5]",
		"padding[0,0]",
		"no_prepend[]",
		"bgcolor[#00000000;false]",
		("image[0,0;%f,%f;%s]"):format(W, H, cm.art("ui_shade.png")),
	}
	if cm.game then
		t[#t + 1] = ("image[%f,%f;%f,%f;%s]"):format(logo.x, logo.y, logo.w, logo.h, cm.art("header.png"))
	else
		t[#t + 1] = "style_type[label;font=bold;font_size=*3]"
		t[#t + 1] = ("label[%f,%f;CEMENTED]"):format(logo.x, logo.y + 0.6)
		t[#t + 1] = "style_type[label;font=;font_size=]"
	end
	t[#t + 1] = menu_formspec(layout, state)

	-- Version, for bug reports
	t[#t + 1] = ("style_type[label;halign=right;valign=center;textcolor=#ffffff66]label[%f,%f;6,0.5;%s]"):format(
			W - 6.4, H - 0.6, cm.esc(core.get_version().string))
	t[#t + 1] = "style_type[label;halign=;valign=;textcolor=]"

	local screen = cm.screens[state.screen]
	if screen and screen.formspec then
		t[#t + 1] = screen.formspec(layout, state)
	end
	return table.concat(t)
end

local function button_handler(this, fields)
	local state = cm.state

	-- Fields are rebuilt on every update, so keep what was typed
	for key, value in pairs(fields) do
		if key:sub(1, 3) == "te_" then
			state.te[key] = value
		end
	end

	for _, entry in ipairs(get_menu_entries()) do
		if fields["cm_menu_" .. entry.id] then
			entry.on_click(this)
			return true
		end
	end

	local screen = cm.screens[state.screen]
	if screen and screen.handle then
		return screen.handle(this, fields, state)
	end
end

local function go_back()
	local state = cm.state
	local screen = cm.screens[state.screen]
	if not cm.game then
		core.close()
	elseif state.screen == "home" then
		cm.set_screen("quit")
	elseif not (screen and screen.on_back and screen.on_back(state)) then
		cm.set_screen("home")
	end
end

local function event_handler(event)
	if event == "MenuQuit" then
		go_back()
		return true
	end
	if event == "WindowInfoChange" then
		return true
	end
	if event == "DialogShow" then
		cm.apply_theme()
		-- A stock dialog may have created or deleted a world
		menudata.worldlist:refresh()
		local name = core.settings:get("cemented_last_world")
		if name and not cm.world_index(name) then
			core.settings:remove("cemented_last_world")
		end
		return true
	end
	return false
end

--------------------------------------------------------------------------------
-- Backdrop. Replaces the engine and per-game theme functions, because stock
-- dialogs call them and must not bring back the engine header or clouds.
--------------------------------------------------------------------------------

function cm.apply_theme()
	core.set_topleft_text("")
	mm_game_theme.clear_single("header")
	mm_game_theme.clear_single("footer")
	mm_game_theme.clear_single("overlay")
	core.set_sky_color("#0b0d10")
	core.set_clouds(false)

	if cm.game and not cm.theme_applied then
		cm.theme_applied = true
		-- Picks background.png or a random background.<n>.png
		mm_game_theme.set_game_single("background", cm.game)
		mm_game_theme.set_music(cm.game)
	end
end

mm_game_theme.set_engine = cm.apply_theme
mm_game_theme.set_game = cm.apply_theme

--------------------------------------------------------------------------------
-- Entry point, replaces the tab setup in builtin/mainmenu/init.lua
--------------------------------------------------------------------------------

function cm.start()
	cm.game = pkgmgr.find_by_gameid(cm.GAME_ID)
	if cm.game then
		-- Only this game's worlds exist as far as the menu is concerned, and the
		-- stock world dialogs read the game from this setting.
		core.settings:set("menu_last_game", cm.GAME_ID)
		menudata.worldlist:set_filtercriteria(cm.GAME_ID)
	else
		cm.state.screen = "missing"
	end

	cm.apply_theme()

	local dlg = dialog_create("cemented_main", get_formspec, button_handler, event_handler)
	ui.set_default("cemented_main")
	dlg:show()
	ui.update()

	-- Still needed for old config files; the dialog is only shown if keys
	-- could not be converted automatically.
	local top = migrate_keybindings(dlg)
	if top ~= dlg then
		cm.skin(top)
	end
end
