-- Cemented main menu: per-world mod selection.
-- SPDX-License-Identifier: LGPL-2.1-or-later
--
-- Changes save as soon as they are made. Mods that are part of the game itself
-- are always on and are not listed: this screen is about add-ons.

local cm = cemented_menu

local function get_mods_dir()
	return core.get_user_path() .. DIR_DELIM .. "mods"
end

-- Same data pkgmgr.enable_mod() expects from dlg_config_world.
local function load_mods(state, world)
	state.mods = {
		world_name = world.name,
		selected_mod = 1,
		list = filterlist.create(
			pkgmgr.preparemodlist,
			pkgmgr.comparemod,
			function(element, uid)
				return element.name == uid
			end,
			function(element)
				return element.type ~= "game" and element.type ~= "worldmods" and
						element.loc ~= "game" and element.loc ~= "worldmods"
			end,
			{ worldpath = world.path, gameid = world.gameid }
		),
	}
	state.mods.list:set_filtercriteria(true)
end

local function get_mods_data(state, world)
	if not state.mods or state.mods.world_name ~= world.name then
		load_mods(state, world)
	end
	return state.mods
end

-- Mirrors check_mod_configuration in dlg_config_world.lua.
-- Returns a table of problems by virtual path, for the status icons.
local function check_mods(world, all_mods)
	local enabled_paths = {}
	for _, mod in ipairs(all_mods) do
		if mod.enabled then
			enabled_paths[mod.virtual_path] = mod.path
		end
	end

	local status = core.check_mod_configuration(world.path, enabled_paths)
	local enabled = {}
	for _, mod in ipairs(status.satisfied_mods) do
		enabled[mod.name] = true
	end
	for _, mod in ipairs(status.unsatisfied_mods) do
		enabled[mod.name] = true
	end

	local problems = {}
	for _, mod in ipairs(status.unsatisfied_mods) do
		local problem = { type = "warning" }
		problems[mod.virtual_path] = problem
		for _, dep in ipairs(mod.unsatisfied_depends) do
			if not enabled[dep] then
				problem.type = "error"
				break
			end
		end
	end
	return problems
end

-- Mirrors the save button of dlg_config_world.lua.
local function save_mods(world, data)
	local worldfile = Settings(world.path .. DIR_DELIM .. "world.mt")
	local stale = worldfile:to_table()
	local was_set = {}

	for _, mod in ipairs(data.list:get_raw_list()) do
		if not mod.is_modpack and not mod.always_on then
			if not mod.name:find("[^a-z0-9_]") then
				if mod.enabled then
					worldfile:set("load_mod_" .. mod.name, mod.virtual_path)
					was_set[mod.name] = true
				elseif not was_set[mod.name] then
					worldfile:remove("load_mod_" .. mod.name)
				end
			elseif mod.enabled then
				gamedata.errormessage = fgettext_ne("Failed to enable mod \"$1\" as it " ..
						"contains disallowed characters. Only characters [a-z0-9_] are allowed.",
						mod.name)
			end
			stale["load_mod_" .. mod.name] = nil
		end
	end

	-- Remove mods that are not present anymore
	for key in pairs(stale) do
		if key:sub(1, 9) == "load_mod_" then
			worldfile:remove(key)
		end
	end

	if not worldfile:write() then
		core.log("error", "Failed to write world config file")
	end
end

local function get_details(mod, x, y, w, h)
	local info = core.get_content_info(mod.path)
	local title = info.title and info.title ~= "" and info.title or mod.name
	local t = {
		"style_type[label;font=bold;font_size=*1.2]",
		("label[%f,%f;%s]"):format(x, y, cm.esc(title)),
		"style_type[label;font=;font_size=]",
	}
	local desc = core.hypertext_escape(info.description or "")
	if info.author and info.author ~= "" then
		desc = "<style color=" .. cm.colors.muted .. ">" ..
				core.hypertext_escape(fgettext_ne("By $1", info.author)) .. "</style>\n" .. desc
	end
	if not mod.is_modpack then
		local deps = pkgmgr.get_dependencies(mod.path)
		if #deps > 0 then
			desc = desc .. "\n\n<style color=" .. cm.colors.muted .. ">" ..
					core.hypertext_escape(fgettext_ne("Requires: $1", table.concat(deps, ", "))) ..
					"</style>"
		end
	end
	t[#t + 1] = cm.text(x, y + 0.35, w, h - 0.35, desc)
	return table.concat(t)
end

cm.screens.mods = {
	formspec = function(layout, state)
		local fs, w, h = cm.panel(layout, fgettext("Mods"))
		local worlds = cm.get_worlds()

		if #worlds == 0 then
			return table.concat({
				fs,
				cm.text(0, 0.2, w, 1.2, core.hypertext_escape(
						fgettext_ne("Mods are chosen per world. Create a world first."))),
				cm.button(0, 1.4, 4, 0.9, "cm_load_new", fgettext("New World"), "primary"),
				"container_end[]",
			})
		end

		local world, world_idx = cm.get_selected_world()
		local data = get_mods_data(state, world)
		local mods = data.list:get_list()
		local names = {}
		for i, v in ipairs(worlds) do
			names[i] = cm.esc(v.name)
		end

		local t = {
			fs,
			cm.caption(0, 0.3, fgettext("World")),
			("dropdown[1.4,0;%f,0.7;cm_mods_world;%s;%d;true]"):format(
				math.min(w - 1.4, 8), table.concat(names, ","), world_idx),
		}

		local list_y = 1
		local list_h = h - list_y - 1
		local list_w = math.floor(w * 0.56 * 100) / 100
		local side_x = list_w + 0.5
		local side_w = w - side_x

		if #mods == 0 then
			t[#t + 1] = cm.text(0, list_y + 0.2, w, 2, core.hypertext_escape(fgettext_ne(
					"No mods installed. Put mods in the mods folder, then come back to this screen.")))
		else
			local problems = check_mods(world, data.list:get_raw_list())
			local tex = core.formspec_escape(defaulttexturedir)
			t[#t + 1] = table.concat({
				"tablecolumns[color;tree;image,align=inline,width=1.5,0=", tex, "blank.png",
					",1=", tex, "checkbox_16.png",
					",2=", tex, "error_icon_orange.png",
					",3=", tex, "error_icon_red.png;text]",
				("table[0,%f;%f,%f;cm_mods_list;%s;%d]"):format(list_y, list_w, list_h,
					pkgmgr.render_packagelist(data.list,
						core.settings:get_bool("show_technical_names"), problems),
					data.selected_mod),
			})

			local mod = mods[data.selected_mod]
			if mod then
				t[#t + 1] = get_details(mod, side_x, list_y + 0.2, side_w, list_h - 1.2)
				local bx, by, bw = side_x, list_y + list_h - 0.8, side_w
				if mod.is_modpack then
					if pkgmgr.is_modpack_entirely_enabled(data.list:get_raw_list(), mod) then
						t[#t + 1] = cm.button(bx, by, bw, 0.8, "cm_mods_off", fgettext("Disable modpack"))
					else
						t[#t + 1] = cm.button(bx, by, bw, 0.8, "cm_mods_on", fgettext("Enable modpack"), "primary")
					end
				elseif mod.enabled then
					t[#t + 1] = cm.button(bx, by, bw, 0.8, "cm_mods_off", fgettext("Disable"))
				else
					t[#t + 1] = cm.button(bx, by, bw, 0.8, "cm_mods_on", fgettext("Enable"), "primary")
				end
			end
		end

		t[#t + 1] = cm.button(0, h - 0.8, 4.5, 0.8, "cm_mods_folder", fgettext("Open Mods Folder"))
		t[#t + 1] = "container_end[]"
		return table.concat(t)
	end,

	handle = function(this, fields, state)
		if fields.cm_load_new then
			cm.set_screen("new_world")
			return true
		end

		if fields.cm_mods_folder then
			local dir = get_mods_dir()
			core.create_dir(dir)
			core.open_dir(dir)
			return true
		end

		local world, world_idx = cm.get_selected_world()
		if not world then
			return
		end

		-- Dropdowns report their value on every event
		local picked_world = tonumber(fields.cm_mods_world or "")
		if picked_world and picked_world ~= world_idx then
			cm.select_world(cm.get_worlds()[picked_world].name)
			state.mods = nil
			return true
		end

		local data = get_mods_data(state, world)
		local function toggle(value)
			if data.list:get_list()[data.selected_mod] then
				-- pkgmgr.enable_mod reads this.data
				pkgmgr.enable_mod({ data = data }, value)
				save_mods(world, data)
			end
		end

		if fields.cm_mods_list then
			local event = core.explode_table_event(fields.cm_mods_list)
			data.selected_mod = event.row
			if event.type == "DCL" then
				toggle()
			end
			return true
		end
		if fields.cm_mods_on then
			toggle(true)
			return true
		end
		if fields.cm_mods_off then
			toggle(false)
			return true
		end
	end,
}
