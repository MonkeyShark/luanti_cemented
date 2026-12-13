-- Cemented main menu: "New World" and "Load World" panels.
-- SPDX-License-Identifier: LGPL-2.1-or-later

local cm = cemented_menu

--------------------------------------------------------------------------------
-- New World
--------------------------------------------------------------------------------

cm.screens.new_world = {
	on_enter = function(state)
		state.te.te_world_name = cm.next_world_name()
		state.te.te_seed = ""
		state.new_world_mode = 1
	end,

	formspec = function(layout, state)
		local fs, w, h = cm.panel(layout, fgettext("New World"))
		local field_w = math.min(w, 10)
		local disabled = cm.get_disabled_settings()
		local t = {
			fs,
			cm.caption(0, 0.2, fgettext("World Name")),
			("field[0,0.5;%f,0.8;te_world_name;;%s]"):format(field_w, cm.esc(state.te.te_world_name)),
			"field_close_on_enter[te_world_name;false]",
			cm.caption(0, 1.7, fgettext("Seed (leave empty for a random world)")),
			("field[0,2;%f,0.8;te_seed;;%s]"):format(field_w, cm.esc(state.te.te_seed)),
			"field_close_on_enter[te_seed;false]",
		}
		if disabled.creative_mode == nil then
			t[#t + 1] = cm.caption(0, 3.2, fgettext("Game Mode"))
			t[#t + 1] = ("dropdown[0,3.5;%f,0.8;cm_new_mode;%s,%s;%d;true]"):format(
					field_w, fgettext("Survival"), fgettext("Creative"), state.new_world_mode)
		end
		t[#t + 1] = cm.button(0, h - 0.9, 4, 0.9, "cm_new_start", fgettext("Start"), "primary")
		t[#t + 1] = cm.button(4.25, h - 0.9, 4, 0.9, "cm_new_advanced", fgettext("World Options"))
		t[#t + 1] = "container_end[]"
		return table.concat(t)
	end,

	handle = function(this, fields, state)
		if fields.cm_new_mode then
			state.new_world_mode = tonumber(fields.cm_new_mode) or 1
		end
		if fields.cm_new_advanced then
			-- The stock dialog has every mapgen option. It always uses
			-- "menu_last_game", which is pinned to this game.
			state.screen = "load"
			cm.open_dialog(this, cm.skin(create_create_world_dlg()))
			return true
		end
		if fields.cm_new_start or fields.key_enter then
			local name = (state.te.te_world_name or ""):trim()
			if name == "" then
				name = cm.next_world_name()
			end
			if menudata.worldlist:uid_exists_raw(name) then
				gamedata.errormessage = fgettext_ne("A world named \"$1\" already exists", name)
				return true
			end
			local world, err = cm.create_world(name, state.te.te_seed or "", state.new_world_mode == 2)
			if not world then
				gamedata.errormessage = err
				return true
			end
			cm.state.world_name = world.name
			cm.start_world(world)
			return true
		end
	end,
}

--------------------------------------------------------------------------------
-- Load World
--------------------------------------------------------------------------------

cm.screens.load = {
	on_enter = function(state)
		local world = cm.get_selected_world()
		if world then
			cm.select_world(world.name)
		end
	end,

	formspec = function(layout, state)
		local fs, w, h = cm.panel(layout, fgettext("Load World"))
		local worlds = cm.get_worlds()

		if #worlds == 0 then
			return table.concat({
				fs,
				cm.text(0, 0.2, w, 1, fgettext_ne("You have no saved worlds yet.")),
				cm.button(0, 1.2, 4, 0.9, "cm_load_new", fgettext("New World"), "primary"),
				"container_end[]",
			})
		end

		local world, idx = cm.get_selected_world()
		local names = {}
		for i, v in ipairs(worlds) do
			names[i] = cm.esc(v.name)
		end

		local list_w = math.floor(w * 0.56 * 100) / 100
		local side_x = list_w + 0.5
		local side_w = w - side_x
		local disabled = cm.get_disabled_settings()

		local t = {
			fs,
			"tablecolumns[text,padding=0.3]",
			("table[0,0;%f,%f;cm_worlds;%s;%d]"):format(list_w, h, table.concat(names, ","), idx),
			"style_type[label;font=bold;font_size=*1.2]",
			("label[%f,0.25;%s]"):format(side_x, cm.esc(world.name)),
			"style_type[label;font=;font_size=]",
		}
		local y = 0.85
		if disabled.creative_mode == nil then
			t[#t + 1] = ("checkbox[%f,%f;cb_creative_mode;%s;%s]"):format(side_x, y,
					fgettext("Creative Mode"), tostring(core.settings:get_bool("creative_mode")))
			y = y + 0.55
		end
		if disabled.enable_damage == nil then
			t[#t + 1] = ("checkbox[%f,%f;cb_enable_damage;%s;%s]"):format(side_x, y,
					fgettext("Enable Damage"), tostring(core.settings:get_bool("enable_damage")))
		end

		t[#t + 1] = cm.button(side_x, h - 2.9, side_w, 1.0, "cm_load_play", fgettext("Play"), "primary")
		t[#t + 1] = cm.button(side_x, h - 1.8, side_w, 0.8, "cm_load_mods", fgettext("Mods"))
		t[#t + 1] = cm.button(side_x, h - 0.8, side_w, 0.8, "cm_load_delete", fgettext("Delete"), "danger")
		-- Delete is last on the form, and Enter must never land on it
		t[#t + 1] = "set_focus[cm_load_play]"
		t[#t + 1] = "container_end[]"
		return table.concat(t)
	end,

	handle = function(this, fields, state)
		local world, idx = cm.get_selected_world()

		if fields.cm_load_new then
			cm.set_screen("new_world")
			return true
		end
		if not world then
			return
		end

		if fields.cm_worlds then
			local event = core.explode_table_event(fields.cm_worlds)
			local picked = cm.get_worlds()[event.row]
			if picked then
				cm.select_world(picked.name)
				if event.type == "DCL" then
					cm.start_world(picked)
				end
			end
			return true
		end

		if fields.cb_creative_mode then
			core.settings:set("creative_mode", fields.cb_creative_mode)
			menu_worldmt(idx, "creative_mode", fields.cb_creative_mode)
			return true
		end
		if fields.cb_enable_damage then
			core.settings:set("enable_damage", fields.cb_enable_damage)
			menu_worldmt(idx, "enable_damage", fields.cb_enable_damage)
			return true
		end

		if fields.cm_load_play or fields.key_enter then
			cm.start_world(world)
			return true
		end
		if fields.cm_load_mods then
			cm.set_screen("mods")
			return true
		end
		if fields.cm_load_delete then
			local raw = menudata.worldlist:raw_index_by_uid(world.name)
			cm.open_dialog(this, cm.skin(create_delete_world_dlg(world.name, raw)))
			return true
		end
	end,
}
