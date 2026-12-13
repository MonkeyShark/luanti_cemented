-- Cemented main menu: join a server by address, or host a world.
-- SPDX-License-Identifier: LGPL-2.1-or-later
--
-- There is deliberately no public server browser. The public list is for the
-- whole engine ecosystem and would lead players into other games.

local cm = cemented_menu

local function get_name(state)
	return (state.te.te_mp_name or core.settings:get("name") or ""):trim()
end

local function server_label(server)
	local text = server.name
	if not text or text == "" then
		text = server.address .. ":" .. server.port
	end
	return cm.esc(text)
end

local function join_tab(state, w, h)
	local favorites = serverlistmgr.get_favorites()
	local form_w = math.floor(w * 0.5 * 100) / 100
	local list_x = form_w + 0.5
	local list_w = w - list_x
	local port_w = 1.8

	local rows = {}
	for i, server in ipairs(favorites) do
		rows[i] = server_label(server)
	end
	state.mp_selected = math.min(state.mp_selected or 0, #favorites)

	local t = {
		cm.caption(0, 1.25, fgettext("Server Address")),
		("field[0,1.55;%f,0.75;te_mp_address;;%s]"):format(form_w - port_w - 0.15, cm.esc(state.te.te_mp_address)),
		"field_close_on_enter[te_mp_address;false]",
		cm.caption(form_w - port_w, 1.25, fgettext("Port")),
		("field[%f,1.55;%f,0.75;te_mp_port;;%s]"):format(form_w - port_w, port_w, cm.esc(state.te.te_mp_port)),
		"field_close_on_enter[te_mp_port;false]",
		cm.caption(0, 2.6, fgettext("Name")),
		("field[0,2.9;%f,0.75;te_mp_name;;%s]"):format(form_w, cm.esc(get_name(state))),
		"field_close_on_enter[te_mp_name;false]",
		cm.caption(0, 3.95, fgettext("Password")),
		("pwdfield[0,4.25;%f,0.75;te_mp_pwd;]"):format(form_w),
		"field_close_on_enter[te_mp_pwd;false]",
		cm.button(0, h - 0.9, 4, 0.9, "cm_mp_join", fgettext("Connect"), "primary"),
		cm.caption(list_x, 1.25, fgettext("Recent Servers")),
		"tablecolumns[text,padding=0.3]",
		("table[%f,1.55;%f,%f;cm_mp_recent;%s;%d]"):format(list_x, list_w, h - 2.5,
				table.concat(rows, ","), state.mp_selected),
	}
	if favorites[state.mp_selected] then
		t[#t + 1] = cm.button(list_x, h - 0.8, list_w, 0.8, "cm_mp_forget", fgettext("Remove"), "danger")
	end
	return table.concat(t)
end

local function host_tab(state, w, h)
	local worlds = cm.get_worlds()
	if #worlds == 0 then
		return cm.text(0, 1.3, w, 1, core.hypertext_escape(fgettext_ne("Create a world first."))) ..
				cm.button(0, 2.3, 4, 0.9, "cm_load_new", fgettext("New World"), "primary")
	end

	local _, idx = cm.get_selected_world()
	local names = {}
	for i, v in ipairs(worlds) do
		names[i] = cm.esc(v.name)
	end
	local form_w = math.min(w, 10)
	return table.concat({
		cm.caption(0, 1.25, fgettext("World")),
		("dropdown[0,1.55;%f,0.75;cm_mp_world;%s;%d;true]"):format(form_w, table.concat(names, ","), idx),
		cm.caption(0, 2.6, fgettext("Name")),
		("field[0,2.9;%f,0.75;te_mp_name;;%s]"):format(form_w - 2, cm.esc(get_name(state))),
		"field_close_on_enter[te_mp_name;false]",
		cm.caption(form_w - 1.8, 2.6, fgettext("Port")),
		("field[%f,2.9;1.8,0.75;te_mp_hostport;;%s]"):format(form_w - 1.8, cm.esc(state.te.te_mp_hostport)),
		"field_close_on_enter[te_mp_hostport;false]",
		cm.caption(0, 3.95, fgettext("Password")),
		("pwdfield[0,4.25;%f,0.75;te_mp_pwd;]"):format(form_w),
		"field_close_on_enter[te_mp_pwd;false]",
		cm.button(0, h - 0.9, 4, 0.9, "cm_mp_host", fgettext("Host Game"), "primary"),
	})
end

cm.screens.multiplayer = {
	on_enter = function(state)
		state.mp_tab = state.mp_tab or "join"
		state.te.te_mp_address = state.te.te_mp_address or core.settings:get("address") or ""
		state.te.te_mp_port = state.te.te_mp_port or core.settings:get("remote_port") or "30000"
		state.te.te_mp_hostport = state.te.te_mp_hostport or core.settings:get("port") or "30000"
		state.mp_selected = 0
	end,

	formspec = function(layout, state)
		local fs, w, h = cm.panel(layout, fgettext("Multiplayer"))
		local c = cm.colors
		local join = state.mp_tab == "join"
		local active = ("bgcolor=%s;textcolor=%s;font=bold;border=false"):format(c.accent, c.accent_dark)
		return table.concat({
			fs,
			join and ("style[cm_mp_tab_join;" .. active .. "]") or "",
			not join and ("style[cm_mp_tab_host;" .. active .. "]") or "",
			"button[0,0;3,0.7;cm_mp_tab_join;", fgettext("Join a Game"), "]",
			"button[3.1,0;3,0.7;cm_mp_tab_host;", fgettext("Host a Game"), "]",
			join and join_tab(state, w, h) or host_tab(state, w, h),
			"container_end[]",
		})
	end,

	handle = function(this, fields, state)
		if fields.cm_mp_tab_join or fields.cm_mp_tab_host then
			state.mp_tab = fields.cm_mp_tab_join and "join" or "host"
			return true
		end
		if fields.cm_load_new then
			cm.set_screen("new_world")
			return true
		end

		local name = get_name(state)
		if state.te.te_mp_name then
			core.settings:set("name", name)
		end

		if state.mp_tab == "host" then
			local world, idx = cm.get_selected_world()
			if not world then
				return
			end
			local picked = tonumber(fields.cm_mp_world or "")
			if picked and picked ~= idx then
				cm.select_world(cm.get_worlds()[picked].name)
				return true
			end
			if fields.cm_mp_host or fields.key_enter then
				local port = (state.te.te_mp_hostport or ""):trim()
				if name == "" then
					gamedata.errormessage = fgettext_ne("Enter a name first.")
				elseif not port:match("^[1-9][0-9]*$") then
					gamedata.errormessage = fgettext_ne("Enter a valid port number.")
				else
					cm.start_world(world, { name = name, password = fields.te_mp_pwd or "", port = port })
				end
				return true
			end
			return
		end

		local favorites = serverlistmgr.get_favorites()
		if fields.cm_mp_recent then
			local event = core.explode_table_event(fields.cm_mp_recent)
			local server = favorites[event.row]
			if server then
				state.mp_selected = event.row
				state.te.te_mp_address = server.address
				state.te.te_mp_port = tostring(server.port)
			end
			return true
		end
		if fields.cm_mp_forget then
			local server = favorites[state.mp_selected]
			if server then
				serverlistmgr.delete_favorite(server)
				state.mp_selected = 0
			end
			return true
		end
		if fields.cm_mp_join or fields.key_enter then
			local address = (state.te.te_mp_address or ""):trim()
			local port = tonumber(state.te.te_mp_port or "")
			if address == "" or not port or port < 1 then
				gamedata.errormessage = fgettext_ne("Enter a server address and port.")
				return true
			end
			if name == "" then
				gamedata.errormessage = fgettext_ne("Enter a name first.")
				return true
			end
			gamedata.mode = "join"
			gamedata.selected_world = 0
			gamedata.playername = name
			gamedata.password = fields.te_mp_pwd or ""
			gamedata.address = address
			gamedata.port = port
			gamedata.allow_login_or_register = "any"
			serverlistmgr.add_favorite({ address = address, port = port })
			core.settings:set("address", address)
			core.settings:set("remote_port", port)
			core.start()
			return true
		end
	end,
}
