-- Cemented main menu: credits and the license texts we must keep reachable.
-- SPDX-License-Identifier: LGPL-2.1-or-later

local cm = cemented_menu

local function read_file(path)
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local text = f:read("*all")
	f:close()
	return text
end

local function legal_path(file)
	return core.get_mainmenu_path() .. DIR_DELIM .. "cemented" .. DIR_DELIM ..
			"legal" .. DIR_DELIM .. file
end

local documents = {
	cm_cr_lgpl = {
		title = "GNU LGPL 2.1",
		path = function() return legal_path("lgpl-2.1.txt") end,
	},
	cm_cr_engine = {
		title = "Engine Asset Credits",
		path = function() return legal_path("engine-credits.txt") end,
	},
	cm_cr_game = {
		title = "Game Licenses",
		path = function() return cm.game.path .. DIR_DELIM .. "LICENSE.txt" end,
	},
}

local function people(list)
	local text = core.hypertext_escape(table.concat(list, "\n"))
	return (text:gsub("%[.-%]", "<muted>%1</muted>"))
end

local function get_credits_text()
	local c = cm.colors
	local conf = Settings(cm.game.path .. DIR_DELIM .. "game.conf")
	local author = conf:get("author") or ""
	local version = core.get_version()

	local credits_json = read_file(core.get_mainmenu_path() .. DIR_DELIM .. "credits.json")
	local engine = credits_json and core.parse_json(credits_json) or {}

	local function heading(text)
		return "<heading>" .. core.hypertext_escape(text) .. "</heading>\n"
	end

	local t = {
		"<tag name=heading color=", c.accent, " font=bold size=20>",
		"<tag name=muted color=", c.muted, ">",
		heading(cm.game.title),
		core.hypertext_escape(fgettext_ne("A game by $1", author)), "\n",
		"<muted>", core.hypertext_escape(version.string), "</muted>\n\n",

		heading(fgettext_ne("Built With")),
		core.hypertext_escape(fgettext_ne(
			"$1 runs on a modified version of the Luanti engine (formerly Minetest), " ..
			"free software under the GNU Lesser General Public License, version 2.1 or later.",
			cm.game.title)), "\n",
		"Copyright (C) 2010-2026 celeron55, Perttu Ahola and the Luanti contributors.\n",
		"https://www.luanti.org\n\n",
		core.hypertext_escape(fgettext_ne(
			"Parts of the game are based on Minetest Game and other community mods. " ..
			"Authors and licenses are listed under Game Licenses.")), "\n\n",
	}

	local sections = {
		{ fgettext_ne("Engine: Core Developers"), engine.core_developers },
		{ fgettext_ne("Engine: Core Team"), engine.core_team },
		{ fgettext_ne("Engine: Active Contributors"), engine.contributors },
		{ fgettext_ne("Engine: Previous Core Developers"), engine.previous_core_developers },
		{ fgettext_ne("Engine: Previous Contributors"), engine.previous_contributors },
	}
	for _, section in ipairs(sections) do
		if section[2] then
			t[#t + 1] = heading(section[1])
			t[#t + 1] = people(section[2])
			t[#t + 1] = "\n\n"
		end
	end
	return table.concat(t)
end

cm.screens.credits = {
	on_enter = function(state)
		state.credits_doc = nil
	end,

	formspec = function(layout, state)
		local doc = documents[state.credits_doc]
		if doc then
			local fs, w, h = cm.panel(layout, doc.title)
			local text = read_file(doc.path()) or "The license text is missing from this install. " ..
					"See https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html"
			return table.concat({
				fs,
				("box[0,0;%f,%f;%s]"):format(w, h - 1, cm.colors.panel_inner),
				("textarea[0.1,0.05;%f,%f;;;%s]"):format(w - 0.2, h - 1.1, cm.esc(text)),
				cm.button(0, h - 0.8, 3, 0.8, "cm_cr_back", fgettext("Back")),
				"container_end[]",
			})
		end

		local fs, w, h = cm.panel(layout, fgettext("Credits"))
		local bw = math.min((w - 0.5) / 3, 4.2)
		return table.concat({
			fs,
			("hypertext[0,0;%f,%f;;%s]"):format(w, h - 1, core.formspec_escape(
					"<global color=" .. cm.colors.text .. ">" .. get_credits_text())),
			cm.button(0, h - 0.8, bw, 0.8, "cm_cr_lgpl", cm.esc(documents.cm_cr_lgpl.title)),
			cm.button(bw + 0.25, h - 0.8, bw, 0.8, "cm_cr_engine", cm.esc(documents.cm_cr_engine.title)),
			cm.button(2 * (bw + 0.25), h - 0.8, bw, 0.8, "cm_cr_game", cm.esc(documents.cm_cr_game.title)),
			"container_end[]",
		})
	end,

	handle = function(this, fields, state)
		for name in pairs(documents) do
			if fields[name] then
				state.credits_doc = name
				return true
			end
		end
		if fields.cm_cr_back then
			state.credits_doc = nil
			return true
		end
	end,

	-- Esc closes an open document before leaving the screen.
	on_back = function(state)
		if state.credits_doc then
			state.credits_doc = nil
			return true
		end
	end,
}
