-- A pretend game for the ScooterBros retrieval app: a flat world with cars, a player, a bank, clothes and a phone.
local ffi = require("ffi")
jit.off()
buffer = {
	create = function(n) return ffi.new("uint8_t[?]", n) end,
	readi32 = function(b, o) return ffi.cast("int32_t*", b + o)[0] end,
	writei32 = function(b, o, v) ffi.cast("int32_t*", b + o)[0] = v end,
	readf32 = function(b, o) return ffi.cast("float*", b + o)[0] end,
	readstring = function(b, o, n) return ffi.string(b + o, n) end,
	writestring = function(b, o, s) ffi.copy(b + o, s, #s) end,
}
local NONE = string.rep("\0", 16)
G = { me = "M1", at = { -1300, -1300, 3 }, cars = {}, made = 0, ride = nil, bank = 1000, stars = 0, male = true, look = "own", logs = {}, notes = {}, goal = nil,
	keys = {}, pad = {}, panel = {}, phone = false, calls = {}, blips = {}, stored = nil, tile = nil, held = 0, most = 0, dim = 8, outfits = {} }
local function h(s) return s .. string.rep(" ", 16 - #s) end
local function car(e) return G.cars[(e:gsub("%s+$", ""))] end
local function is_me(e) return e == h(G.me) end
function new_car(key, x, y, z, turn)
	G.made = G.made + 1
	local id = "C" .. G.made
	G.cars[id] = { id = id, key = key, x = x, y = y, z = z, h = turn or 0, health = 1000, speed = 0, born = G.t, doors = {}, solid = true }
	return id, G.cars[id]
end
local sets, items = {}, {}
local N = {}
N["PLAYER::PLAYER_PED_ID"] = function() return G.me and h(G.me) or NONE end
N["ENTITY::DOES_ENTITY_EXIST"] = function(e) return is_me(e) or car(e) ~= nil end
N["ENTITY::GET_ENTITY_COORDS"] = function(e)
	if is_me(e) then if G.ride then local c = G.cars[G.ride] return c.x, c.y, c.z end return G.at[1], G.at[2], G.at[3] end
	local c = car(e)
	if c.on then c = G.cars[c.on] end
	return c.x, c.y, c.z
end
N["ENTITY::GET_ENTITY_HEADING"] = function(e) return is_me(e) and 0 or car(e).h end
N["ENTITY::GET_ENTITY_MODEL"] = function(e) return car(e).key:lower() end
N["ENTITY::GET_ENTITY_SPEED"] = function(e) return car(e).speed end
N["ENTITY::IS_ENTITY_DEAD"] = function(e) if is_me(e) then return G.dead == true end return car(e).dead == true end
N["ENTITY::IS_ENTITY_A_VEHICLE"] = function(e) return car(e) ~= nil end
N["ENTITY::IS_ENTITY_ON_SCREEN"] = function() return G.seen == true end
N["PED::IS_PED_IN_ANY_VEHICLE"] = function(e) assert(is_me(e)) return G.ride ~= nil end
N["PED::GET_VEHICLE_PED_IS_USING"] = function() return G.ride and h(G.ride) or NONE end
N["PED::IS_PED_MALE"] = function() return G.male end
N["PLAYER::GET_PLAYER_WANTED_LEVEL"] = function(e) assert(is_me(e)) return G.stars end
N["PLAYER::SET_PLAYER_WANTED_LEVEL"] = function(e, n) assert(is_me(e) and n >= 1 and n <= 2) G.stars = n end
N["PLAYER::IS_PLAYER_BEING_ARRESTED"] = function() return G.arrest == true end
N["DLC::GET_IS_LOADING_SCREEN_ACTIVE"] = function() return G.loading == true end
N["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return G.scene == true end
N["VISE::_BANK_CREDIT"] = function(n) assert(n >= 50 and n <= 1200 and n % 10 == 0, "odd pay " .. n) if G.bank_broken then error("internal fault") end if G.bank_full then return 0 end G.bank = G.bank + n return n end
N["ITEMSETS::CREATE_ITEMSET"] = function() table.insert(sets, {}) return #sets end
N["ITEMSETS::_CLEAR_ITEMSET"] = function(s) sets[s] = {} end
N["VOLUME::_CREATE_VOLUME_BY_HASH"] = function(_, x, y, z, _, _, _, a, b, c) G.box = { x, y, z, a, b, c } return 5 end
N["VOLUME::DELETE_VOLUME"] = function() G.box = nil end
N["0xD0BFF476779E8E5E"] = function(_, s, what)
	assert(what == 2)
	for id, c in pairs(G.cars) do
		if not c.late or G.t > c.late then
			if math.abs(c.x - G.box[1]) < G.box[4] / 2 and math.abs(c.y - G.box[2]) < G.box[5] / 2 then table.insert(sets[s], id) end
		end
	end
	return #sets[s]
end
-- The game takes its two values the other way round when G.other_way is set.
N["ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET"] = function(i, s) if G.other_way then i, s = s, i end if sets[s] == nil or sets[s][i + 1] == nil then return 0 end table.insert(items, sets[s][i + 1]) return #items end
N["0x2B1050F111FB3F50"] = function(i) return h(items[i]) end
N["STREAMING::IS_MODEL_VALID"] = function(k) return not (G.unknown and k == "0X" .. G.unknown) end
N["STREAMING::REQUEST_MODEL"] = function() end
N["STREAMING::HAS_MODEL_LOADED"] = function() return not G.no_models end
N["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"] = function() end
N["VISE::_CREATE_VEHICLE"] = function(k, x, y, z, turn) if G.refuse then return -1 end local _, c = new_car(k, x, y, z, turn) c.late = G.t + 0.5 return 1 end
N["ENTITY::SET_ENTITY_AS_MISSION_ENTITY"] = function(e) car(e).ours = true end
N["VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY"] = function() return true end
N["VEHICLE::SET_VEHICLE_DOORS_LOCKED"] = function(e, n) assert(n == 1) car(e).open = true end
N["VEHICLE::GET_VEHICLE_BODY_HEALTH"] = function(e) return car(e).health end
N["VEHICLE::SET_VEHICLE_ALARM"] = function(e, on) car(e).alarm = on end
N["VEHICLE::START_VEHICLE_ALARM"] = function(e) assert(car(e).alarm) car(e).loud = true end
N["VEHICLE::SET_VEHICLE_DOOR_OPEN"] = function(e, n) car(e).doors[n] = true end
N["ENTITY::DELETE_ENTITY"] = function(b) local e = ffi.string(b, 16) local c = assert(car(e), "deleted twice") assert(c.ours, "not ours to delete") assert(G.ride ~= c.id, "deleted under you") G.cars[c.id] = nil end
N["ENTITY::SET_ENTITY_COLLISION"] = function(e, on) car(e).solid = on end
N["ENTITY::ATTACH_ENTITY_TO_ENTITY"] = function(e, to, bone, a, b) assert(bone == 0 and b < 0 and not car(e).solid) car(e).on = car(to).id end
N["ENTITY::DETACH_ENTITY"] = function(e) car(e).on = nil end
N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"] = function(e, x, y, z) assert(x == x) local c = car(e) c.x, c.y, c.z = x, y, z end
N["ENTITY::SET_ENTITY_HEADING"] = function(e, a) car(e).h = a end
N["MISC::GET_MODEL_DIMENSIONS"] = function(_, lo, hi) for i, v in ipairs({ 0.9, 2.3, 0.7 }) do ffi.cast("float*", lo + (i - 1) * G.dim)[0] = -v ffi.cast("float*", hi + (i - 1) * G.dim)[0] = v end end
-- Clothes: a collection is a copy of what is worn, and what was put in.
N["MISC::_REQUEST_OUTFIT_COLLECTION"] = function() if G.no_outfit then return 0 end table.insert(G.outfits, { t = G.t }) return #G.outfits end
N["MISC::_COPY_PED_OUTFIT_TO_COLLECTION"] = function(e, c) assert(is_me(e)) G.outfits[c].look = G.look return true end
N["MISC::_INSERT_OUTFIT_COLLECTION_ITEM"] = function(c, k) assert(k == (G.male and "0x44E21C90D18B497C" or "0x44E21C90E0FB4903")) G.outfits[c].look = G.outfits[c].look .. "+helmet" return true end
N["VISE::_LOAD_OUTFIT_COLLECTION"] = function(c) return G.outfits[c].look ~= nil end
N["MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION"] = function(c) assert(not G.outfits[c].freed) return h("O" .. c) end
N["MISC::_HAS_OUTFIT_REQUEST_LOADED"] = function(o) return not G.no_clothes and G.t - G.outfits[tonumber(o:match("%d+"))].t > 1 end
N["INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED"] = function(e, o) assert(is_me(e)) G.look = G.outfits[tonumber(o:match("%d+"))].look return true end
N["MISC::_RELEASE_OUTFIT_COLLECTION"] = function(c) assert(not G.outfits[c].freed) G.outfits[c].freed = true end
function outfits_left() local n = 0 for _, o in ipairs(G.outfits) do if not o.freed then n = n + 1 end end return n end
N["VISE::_SHOW_OBJECTIVE"] = function(b) assert(G.goal == nil, "two goals") G.goal = ffi.string(b) return 8 end
N["VISE::_CLEAR_OBJECTIVE"] = function() assert(G.goal) G.goal = nil return true end
N["PAD::IS_CONTROL_PRESSED"] = function(_, a) return G.control ~= nil and G.control[a] == true end
N["PAD::DISABLE_CONTROL_ACTION"] = function() G.held = G.t end
N["PAD::SET_CONTROL_VALUE_NEXT_FRAME"] = function(_, a) if a == 0x308588E6 and not G.stuck then G.phone = false end return true end
N["GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION"] = function(w, b) buffer.writei32(w, 0, 1920) buffer.writei32(b, 0, 1080) end

G.t = 0
local tick, unload
local function trim(e) return e end
vise = {
	mm3_64 = function(s) return "0X" .. s:upper() end, joaat = function() return 7 end,
	log = function(s) assert(#s <= 256) table.insert(G.logs, s) end,
	on_tick = function(f) tick = f end, on_unload = function(f) unload = f end,
	storage = { get = function() return G.stored end, set = function(_, v) G.stored = { jobs = v.jobs, earned = v.earned } return true end },
	input = { is_down = function(k) return G.keys[k] == true end, pad_is_down = function(k) return G.pad[k] == true end },
	native = { handle_valid = function(e) return type(e) == "string" and #e == 16 and e ~= NONE end,
		call = function(name, sig, ...)
			G.calls[name] = (G.calls[name] or 0) + 1
			local given = sig:match("^(.-)%->")
			local want = select(2, given:gsub("[^,]+", "")) + 2 * select(2, given:gsub("v3", ""))
			assert(select("#", ...) == want, name .. " got the wrong number of values")
			if G.fault == name then error("internal fault") end
			return assert(N[name], "not a call this test knows: " .. name)(...)
		end },
	gameui = { notice = function(kind, title, text) assert(kind == "tip" and type(title) == "string" and type(text) == "string") table.insert(G.notes, title .. "|" .. text) return 1 end,
		picture_load = function(path) assert(io.open(G.folder .. "/" .. path, "rb")):close() return "0x1C0" end,
		phone = { is_open = function() return G.phone end,
			app_add = function(id, label) assert(id == "scooterbros_retrieval" and label == "SB Retrieval") if not G.phone then return nil, "unavailable" end G.tile = 3 return 3 end,
			app_remove = function() G.tile = nil end, app_poll = function(id) if G.pressed then G.pressed = false return id end end } },
}
package.preload.world_nav = function()
	return { COLORS = { YELLOW = 1, OBJECTIVE = 2 }, BlipTracker = { new = function() return {
		add_coord_blip = function(_, x, y, z, o) assert(o.gps_slot == 2 or o.gps_slot == 3, "a route slot that the game does not have, or that is not ours") G.blips = { { x, y, z } } return 1 end, cleanup = function() G.blips = {} return 0 end, tick = function() end } end } }
end
function start(folder, vise_lib)
	G.folder = folder
	package.preload.ui_kit_font = assert(loadfile(vise_lib .. "/ui_kit_font.luau"))
	package.preload.ui_kit_draw = assert(loadfile(folder .. "/../tests/fake_draw.lua"))
	for _, name in ipairs({ "cat_and_mouse", "scooterbros_world", "scooterbros_screen", "scooterbros_places", "scooterbros_cars" }) do
		package.preload[name] = assert(loadfile(folder .. "/lib/" .. name .. ".luau"))
	end
	assert(loadfile(folder .. "/scooterbros.luau"))()
end
function run(seconds)
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		G.t, G.panel = G.t + 0.05, {}
		tick(0.05)
		G.most = math.max(G.most, #G.panel)
	end
end
function tap(name) G.pad[name] = true run(0.1) G.pad[name] = nil run(0.1) end
function stop(reason) unload(reason) end
function open_app() G.phone = true run(1.5) G.pressed = true run(1.0) G.phone = false run(1.2) end
-- Presses the row of the open app that has this text.
function choose(n) for _ = 2, n do tap("DPAD_DOWN") end tap("A") end
function count_cars(what) local n = 0 for _, c in pairs(G.cars) do if (what == nil) or (c.key == "0XEBOOST") == (what == "scooter") then n = n + 1 end end return n end
function find(what) for id, c in pairs(G.cars) do if (c.key == "0XEBOOST") == (what == "scooter") and c.ours then return id, c end end end
function said(what) for _, n in ipairs(G.notes) do if n:find(what, 1, true) then return n end end end
function logged(what) for _, n in ipairs(G.logs) do if n:find(what, 1, true) then return n end end end
function dump(list) local out = {} for i, p in ipairs(list) do local row = {} for n = 1, #p do row[n] = tostring(p[n]):gsub("%s", "_") end out[i] = table.concat(row, " ") end return table.concat(out, "\n") end
