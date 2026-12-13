-- Cemented main menu: world handling shared between screens.
-- SPDX-License-Identifier: LGPL-2.1-or-later

local cm = cemented_menu

function cm.get_worlds()
	return menudata.worldlist:get_list()
end

-- Index of a world in cm.get_worlds(), or nil.
function cm.world_index(name)
	for i, world in ipairs(cm.get_worlds()) do
		if world.name == name then
			return i
		end
	end
end

-- The world last played, or else the first one.
function cm.get_last_world()
	local worlds = cm.get_worlds()
	local idx = cm.world_index(core.settings:get("cemented_last_world"))
	return worlds[idx or 1]
end

-- Selected world on the "load" and "mods" screens.
function cm.get_selected_world()
	local worlds = cm.get_worlds()
	local idx = cm.world_index(cm.state.world_name)
	if idx then
		return worlds[idx], idx
	end
	local world = cm.get_last_world()
	if world then
		cm.state.world_name = world.name
		return world, cm.world_index(world.name)
	end
end

function cm.select_world(name)
	cm.state.world_name = name
	-- Syncs creative_mode and enable_damage between world.mt and settings
	menu_worldmt_legacy(cm.world_index(name))
end

-- Settings the game forces, from game.conf: { name = forced_value }.
function cm.get_disabled_settings()
	local conf = Settings(cm.game.path .. DIR_DELIM .. "game.conf")
	local ret = {}
	for _, value in ipairs((conf:get("disabled_settings") or ""):split()) do
		value = value:trim()
		if value:sub(1, 1) == "!" then
			ret[value:sub(2)] = true
		else
			ret[value] = false
		end
	end
	return ret
end

local function apply_disabled_settings()
	for name, value in pairs(cm.get_disabled_settings()) do
		if name ~= "enable_server" then
			core.settings:set_bool(name, value)
		end
	end
end

-- Launches a world from cm.get_worlds().
-- `host` is nil for singleplayer, or { name =, password =, port = }.
function cm.start_world(world, host)
	menu_worldmt_legacy(cm.world_index(world.name))
	apply_disabled_settings()

	core.settings:set("cemented_last_world", world.name)
	core.settings:set("menu_last_game", cm.GAME_ID)
	gamedata.selected_world = menudata.worldlist:raw_index_by_uid(world.name)

	if host then
		gamedata.mode = "host"
		gamedata.playername = host.name
		gamedata.password = host.password
		gamedata.port = host.port
		gamedata.address = ""
		core.settings:set("port", host.port)
		-- The public server list is not part of this game
		core.settings:set_bool("server_announce", false)
	else
		gamedata.mode = "singleplayer"
	end

	core.start()
end

-- Makes a new Cemented world. Returns the world, or nil and an error message.
function cm.create_world(name, seed, creative)
	local conf = Settings(cm.game.path .. DIR_DELIM .. "game.conf")
	local err = core.create_world(name, cm.GAME_ID, {
		fixed_map_seed = seed,
		mg_name = conf:get("default_mapgen") or core.settings:get("mg_name"),
	})
	if err then
		return nil, err
	end

	menudata.worldlist:refresh()
	local world = cm.get_worlds()[cm.world_index(name) or 0]
	if not world then
		return nil, fgettext_ne("The world could not be created.")
	end

	local disabled = cm.get_disabled_settings()
	local world_conf = Settings(world.path .. DIR_DELIM .. "world.mt")
	if disabled.creative_mode == nil then
		world_conf:set_bool("creative_mode", creative)
	end
	if disabled.enable_damage == nil then
		world_conf:set_bool("enable_damage", not creative)
	end
	world_conf:write()
	return world
end

-- A free default name such as "New World 2".
function cm.next_world_name()
	local base = fgettext_ne("New World")
	local name, n = base, 1
	while menudata.worldlist:uid_exists_raw(name) do
		n = n + 1
		name = base .. " " .. n
	end
	return name
end
