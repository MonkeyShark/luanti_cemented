-- Cemented main menu: shared look and small formspec helpers.
-- SPDX-License-Identifier: LGPL-2.1-or-later

cemented_menu = {
	GAME_ID = "cemented",
	-- Set in cemented_menu.start(), nil if the game data is missing.
	game = nil,
	-- Current screen state, see init.lua.
	state = { screen = "home", te = {} },
	screens = {},
}
local cm = cemented_menu

cm.colors = {
	accent = "#e0a23c",
	accent_dark = "#14110c",
	text = "#e4e2da",
	muted = "#a6a49c",
	panel = "#0b0c0ee0",
	panel_inner = "#ffffff12",
	button = "#ffffff1c",
	button_hover = "#ffffff38",
	danger_hover = "#a8322a",
}

function cm.esc(s)
	return core.formspec_escape(tostring(s or ""))
end

-- Path to an image in the game's menu folder, formspec-escaped.
function cm.art(file)
	if not cm.game then
		return ""
	end
	return cm.esc(cm.game.path .. DIR_DELIM .. "menu" .. DIR_DELIM .. file)
end

-- Window size in formspec units. Keeps a usable minimum on tiny windows.
function cm.get_size()
	local window = core.get_window_info()
	local w, h = window.max_formspec_size.x, window.max_formspec_size.y
	local scale = math.max(15.5 / w, 11 / h, 1)
	return w * scale, h * scale
end

-- Everything on the left hand side stays put between screens; panels are
-- placed relative to this.
function cm.get_layout()
	local W, H = cm.get_size()
	local logo_w = math.min(W * 0.42, 11)
	local logo_h = logo_w * 191 / 1024 -- aspect ratio of menu/header.png
	local menu_x = 0.9
	local menu_w = math.min(W * 0.34, 7)
	local panel_x = menu_x + menu_w + 0.5
	local panel_y = 0.75 + logo_h + 0.45
	local panel_w = math.min(W - panel_x - 0.9, 17)
	local panel_h = H - panel_y - 1.1
	return {
		W = W, H = H,
		logo = { x = menu_x - 0.1, y = 0.75, w = logo_w, h = logo_h },
		menu = { x = menu_x, y = panel_y, w = menu_w, h = panel_h + 0.45 },
		panel = { x = panel_x, y = panel_y, w = panel_w, h = panel_h },
	}
end

-- Button with one of the panel styles: "primary", "danger" or nil.
function cm.button(x, y, w, h, name, label, kind)
	local c = cm.colors
	local style = ""
	if kind == "primary" then
		style = ("style[%s;bgcolor=%s;textcolor=%s;font=bold;border=false]"):format(
				name, c.accent, c.accent_dark)
	elseif kind == "danger" then
		style = ("style[%s:hover;bgcolor=%s]"):format(name, c.danger_hover)
	end
	return style .. ("button[%f,%f;%f,%f;%s;%s]"):format(x, y, w, h, name, label)
end

-- Label for the field that follows it.
function cm.caption(x, y, text)
	return ("style_type[label;textcolor=%s]label[%f,%f;%s]style_type[label;textcolor=%s]"):format(
			cm.colors.muted, x, y, text, cm.colors.text)
end

-- Wrapped text. `text` must already be hypertext-safe.
function cm.text(x, y, w, h, text)
	return ("hypertext[%f,%f;%f,%f;;%s]"):format(x, y, w, h, core.formspec_escape(
			"<global color=" .. cm.colors.text .. ">" .. text))
end

-- Styles for everything inside a panel.
function cm.panel_styles()
	local c = cm.colors
	return table.concat({
		"style_type[button;border=false;bgcolor=", c.button, ";textcolor=", c.text, "]",
		"style_type[button:hover;bgcolor=", c.button_hover, ";textcolor=#ffffff]",
		"style_type[label;textcolor=", c.text, "]",
		"style_type[checkbox;textcolor=", c.text, "]",
		"tableoptions[background=", c.panel_inner, ";border=false;highlight=", c.accent,
			"60;highlight_text=#ffffff;color=", c.text, "]",
	})
end

-- Opens a titled panel. Close with "container_end[]".
-- Returns the formspec and the size of the area inside the panel.
function cm.panel(layout, title)
	local c = cm.colors
	local p = layout.panel
	local pad = 0.5
	local title_h = 1.0
	local fs = table.concat({
		("box[%f,%f;%f,%f;%s]"):format(p.x, p.y, p.w, p.h, c.panel),
		("box[%f,%f;%f,0.05;%s]"):format(p.x, p.y, p.w, c.accent),
		cm.panel_styles(),
		"style_type[label;font=bold;font_size=*1.5]",
		("label[%f,%f;%s]"):format(p.x + pad, p.y + 0.55, title:upper()),
		"style_type[label;font=;font_size=]",
		("container[%f,%f]"):format(p.x + pad, p.y + pad + title_h - 0.2),
	})
	return fs, p.w - 2 * pad, p.h - 2 * pad - title_h + 0.2
end

-- Makes one of the engine's stock dialogs match the menu: flat buttons, and no
-- engine name in any text it shows (settings descriptions and so on).
-- URLs are lowercase, so they are not affected.
function cm.skin(dlg)
	local c = cm.colors
	local styles = table.concat({
		"style_type[button;border=false;bgcolor=", c.button, ";textcolor=", c.text, "]",
		"style_type[button:hover;border=false;bgcolor=", c.button_hover, ";textcolor=#ffffff]",
	})
	local get_formspec = dlg.formspec
	dlg.formspec = function(...)
		local fs = get_formspec(...)
		fs = fs:gsub("(size%[[^%]]*%])", function(size)
			return size .. styles
		end, 1)
		fs = fs:gsub("Luanti", "Cemented"):gsub("Minetest", "Cemented")
		return fs
	end
	return dlg
end

-- Opens a stock dialog on top of the menu.
function cm.open_dialog(this, dlg)
	if not dlg then
		return
	end
	dlg:set_parent(this)
	this:hide()
	dlg:show()
end
