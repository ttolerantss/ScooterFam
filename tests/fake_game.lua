-- A pretend game for the Scooter Fam app: a flat world with cars, a player, a bank, clothes and a phone.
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
	keys = {}, pad = {}, panel = {}, phone = false, calls = {}, blips = {}, stored = nil, tile = nil, held = 0, most = 0, dim = 8, outfits = {}, glass = {}, shown = nil, surfaces = {}, onto = 0, hand = true, sprites = 0, full = 0 }
local function h(s) return s .. string.rep(" ", 16 - #s) end
local function car(e) return G.cars[(e:gsub("%s+$", ""))] end
local function is_me(e) return e == h(G.me) end
function new_car(key, x, y, z, turn)
	G.made = G.made + 1
	local id = "C" .. G.made
	G.cars[id] = { id = id, key = key, x = x, y = y, z = z, h = turn or 0, health = 1000, engine = 1000, mods = {}, speed = 0, born = G.t, doors = {}, solid = true }
	return id, G.cars[id]
end
local sets, items = {}, {}
local N = {}
N["PLAYER::PLAYER_PED_ID"] = function() return G.me and h(G.me) or NONE end
local PHONE = h("PHONE")
N["ENTITY::DOES_ENTITY_EXIST"] = function(e) if e == h("W") then return G.worker ~= nil and G.t > G.worker.from end if e == PHONE then return G.phone and G.hand and (G.car_phone or not G.ride) end return is_me(e) or car(e) ~= nil end
N["ENTITY::GET_ENTITY_COORDS"] = function(e)
	if is_me(e) then if G.ride then local c = G.cars[G.ride] return c.x, c.y, c.z end return G.at[1], G.at[2], G.at[3] end
	local c = car(e)
	if c.on then c = G.cars[c.on] end
	return c.x, c.y, c.z
end
N["ENTITY::GET_ENTITY_HEADING"] = function(e) return is_me(e) and 0 or car(e).h end
N["ENTITY::GET_ENTITY_MODEL"] = function(e) if G.worker and e == h("W") then return G.worker.key:lower() end if e == PHONE then return 77 end return car(e).key:lower() end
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
G.cash = 200
N["VISE::_BANK_ROOM"] = function() return G.bank_full and (type(G.bank_full) == "number" and G.bank_full or 0) or 14000 end
N["VISE::_ADD_CASH"] = function(what, n)
	assert(what == 0x96F2DE61 and n >= 0)
	if G.no_wallet then return -1 end
	assert(G.cash + n <= 999999999, "more than the game counts")
	G.cash = G.cash + n
	return G.cash
end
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
N["STREAMING::IS_MODEL_VALID"] = function(k) if k:find("SCOOTERBROS") then return G.workers == true end return not (G.unknown and k == "0X" .. G.unknown) end
N["STREAMING::REQUEST_MODEL"] = function() end
N["STREAMING::HAS_MODEL_LOADED"] = function() return not G.no_models end
N["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"] = function() end
N["VISE::_CREATE_VEHICLE"] = function(k, x, y, z, turn) if G.refuse then return -1 end local _, c = new_car(k, x, y, z, turn) c.late = G.t + 0.5 return 1 end
-- A Scooter Bros worker, who comes half a second after being asked for.
N["VISE::_CREATE_PED"] = function(k, x, y, z) assert(G.worker == nil, "two workers") if G.refuse_worker then return 0 end G.hired = (G.hired or 0) + 1 G.worker = { key = k, at = { x, y, z }, from = G.t + (G.slow_worker or 0.5) } return 1 end
N["PED::GET_CLOSEST_PED"] = function(x, y, _, r, _, _, b) local w = G.worker if w == nil or G.t <= w.from or math.abs(x - w.at[1]) + math.abs(y - w.at[2]) > r then return false end buffer.writestring(b, 0, h("W")) return true end
N["ENTITY::SET_ENTITY_VISIBLE"] = function(e, on) assert(e == h("W") and on == false) G.worker.hidden = true end
N["VISE::_GET_OUTFIT_COLLECTION_ITEM"] = function(c, i) local w = G.outfits[c].worker assert(w, "only the worker is read") return w[i + 1] or "0x0000000000000000" end
N["MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG"] = function(c) return G.outfits[c].only == G.hat end
N["ENTITY::SET_ENTITY_AS_MISSION_ENTITY"] = function(e) if e == h("W") then return end car(e).ours = true end
N["VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY"] = function() return true end
N["VEHICLE::SET_VEHICLE_DOORS_LOCKED"] = function(e, n) assert(n == 1) car(e).open = true end
N["VEHICLE::GET_VEHICLE_BODY_HEALTH"] = function(e) return car(e).health end
N["VEHICLE::SET_VEHICLE_ALARM"] = function(e, on) car(e).alarm = on end
N["VEHICLE::START_VEHICLE_ALARM"] = function(e) assert(car(e).alarm) car(e).loud = true end
N["VEHICLE::SET_VEHICLE_DOOR_OPEN"] = function(e, n) car(e).doors[n] = true end
N["ENTITY::DELETE_ENTITY"] = function(b) local e = ffi.string(b, 16) if e == h("W") then assert(G.worker, "sent away twice") G.worker = nil return end local c = assert(car(e), "deleted twice") assert(c.ours, "not ours to delete") assert(G.ride ~= c.id, "deleted under you") G.cars[c.id] = nil end
N["ENTITY::SET_ENTITY_COLLISION"] = function(e, on) car(e).solid = on end
N["ENTITY::ATTACH_ENTITY_TO_ENTITY"] = function(e, to, bone, a, b) assert(bone == 0 and b < 0 and not car(e).solid) car(e).on = car(to).id end
N["ENTITY::DETACH_ENTITY"] = function(e) car(e).on = nil end
N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"] = function(e, x, y, z) assert(x == x) local c = car(e) c.x, c.y, c.z = x, y, z end
N["ENTITY::SET_ENTITY_HEADING"] = function(e, a) car(e).h = a end
N["MISC::GET_MODEL_DIMENSIONS"] = function(_, lo, hi) for i, v in ipairs({ 0.9, 2.3, 0.7 }) do ffi.cast("float*", lo + (i - 1) * G.dim)[0] = -v ffi.cast("float*", hi + (i - 1) * G.dim)[0] = v end end
-- Clothes: a collection is a copy of what is worn, and what was put in.
N["MISC::_REQUEST_OUTFIT_COLLECTION"] = function() if G.no_outfit then return 0 end table.insert(G.outfits, { t = G.t }) return #G.outfits end
N["MISC::_COPY_PED_OUTFIT_TO_COLLECTION"] = function(e, c) if e == h("W") then G.outfits[c].worker = G.worker_wears or { "0x44e21c9011111111", "0xaabbccddd18b497c" } return true end assert(is_me(e)) G.outfits[c].look = G.look return true end
N["MISC::_INSERT_OUTFIT_COLLECTION_ITEM"] = function(c, k) if G.outfits[c].look == nil then G.outfits[c].only = k return true end local style, item = k:match("^0x(%x%x%x%x%x%x%x%x)(%x+)$") if k == G.hat then G.style = "hat" G.outfits[c].look = G.outfits[c].look .. "+helmet" return true end assert(item == (G.male and "D18B497C" or "E0FB4903")) G.style = style if G.no_style == style then return false end G.outfits[c].look = G.outfits[c].look .. "+helmet" G.outfits[c].style = style return true end
N["VISE::_LOAD_OUTFIT_COLLECTION"] = function(c) return G.outfits[c].look ~= nil end
N["MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION"] = function(c) assert(not G.outfits[c].freed) return h("O" .. c) end
N["MISC::_HAS_OUTFIT_REQUEST_LOADED"] = function(o) local w = G.outfits[tonumber(o:match("%d+"))] if G.slow_style and w.style == G.slow_style then return false end return not G.no_clothes and G.t - G.outfits[tonumber(o:match("%d+"))].t > 1 end
N["INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED"] = function(e, o) assert(is_me(e)) G.look = G.outfits[tonumber(o:match("%d+"))].look return true end
N["MISC::_RELEASE_OUTFIT_COLLECTION"] = function(c) assert(not G.outfits[c].freed) G.outfits[c].freed = true end
function outfits_left() local n = 0 for _, o in ipairs(G.outfits) do if not o.freed then n = n + 1 end end return n end
N["VISE::_SHOW_OBJECTIVE"] = function(b) assert(G.goal == nil, "two goals") G.goal = ffi.string(b) return 8 end
N["VISE::_CLEAR_OBJECTIVE"] = function() assert(G.goal) G.goal = nil return true end
N["PAD::IS_CONTROL_PRESSED"] = function(_, a) return G.control ~= nil and G.control[a] == true and not (G.off[a] and not G.reads_off) end
-- As in the game: an action that is held back reads as not pressed, for the rest of that frame.
G.off = {}
N["PAD::DISABLE_CONTROL_ACTION"] = function(_, a) G.held = G.t G.off[a] = true if G.control and G.control[a] and a ~= 0x22A3B800 then G.kept = true end end
-- Back closes the phone, unless it is held back in the same frame.
N["PAD::SET_CONTROL_VALUE_NEXT_FRAME"] = function(_, a, v) assert(v == 1 and not G.claimed) G.backs = (G.backs or 0) + 1 if a == 0x22A3B800 and not G.off[a] and not G.stuck_phone then G.phone = false end return true end
N["PED::IS_PED_RAGDOLL"] = function(e) assert(is_me(e)) return G.fell == true end
N["ENTITY::IS_ENTITY_IN_AIR"] = function(e) return car(e).air == true end
N["ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING"] = function(e) return car(e).hit == true end
N["VEHICLE::GET_VEHICLE_ENGINE_HEALTH"] = function(e) return car(e).engine end
-- Paint: a look brings its parts, and a part goes on when its slot is free.
local SLOT = { [0xC6F36797] = 1, [0x10E76CF8] = 2, [0x96322EB7] = 3, [7] = 4, [0xC8F9DE8D] = 1, [0xF4C66348] = 2, [0xDF241E6F] = 3, [0x715FD87B] = 4, [0x3A6BE446] = 5 }
N["VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH"] = function(e, look)
	if look ~= 0x5D6ECA10 then
		assert(car(e).key ~= "0XEBOOST" and G.ride ~= e and G.stored.try_look == 1, "a look at a bad time")
		car(e).look, car(e).health, car(e).engine = look, 990, 990 -- the new parts change what it counts
		return
	end
	assert(car(e).key == "0XEBOOST")
	car(e).mods = { 0xC6F36797, 0x10E76CF8, 0x96322EB7, 7, 0x3A6BE446 } end
N["VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"] = function(e, item) local m = car(e).mods if m[SLOT[item]] == item then m[SLOT[item]] = nil end end
N["VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE"] = function(e, item, x) assert(x == false) local m = car(e).mods assert(m[SLOT[item]] == nil, "slot taken") m[SLOT[item]] = item end
-- The phone in the hand and its screen. Surface 9 is the phone's own, 1 the picture on the monitor.
N["MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED"] = function(e) assert(is_me(e)) return 77 end
N["ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND"] = function() return NONE end
N["ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND"] = function() return G.phone and G.hand and (G.car_phone or not G.ride) and PHONE or NONE end
N["HUD::_GET_ENTITY_RENDER_TARGET_ID"] = function(e) assert(e == PHONE) if G.no_target then return -1 end return G.shown or 9 end
N["GRAPHICS::_ALLOCATE_RENDER_TARGET"] = function(w, b, f) assert(w == 660 and b == 1156 and f == 28) table.insert(G.surfaces, true) return 100 + #G.surfaces end
N["GRAPHICS::_DEALLOCATE_RENDER_TARGET"] = function(id) assert(G.surfaces[id - 100] and G.shown ~= id, "freed while shown") G.surfaces[id - 100] = false end
N["GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY"] = function(e, slot, id) assert(e == PHONE and slot == 0 and (id == 9 or G.surfaces[id - 100])) G.shown = id ~= 9 and id or nil return 1 end
N["HUD::GET_DEFAULT_SCRIPT_RENDERTARGET_RENDER_ID"] = function() return 1 end
N["HUD::SET_TEXT_RENDER_ID"] = function(id) assert(id == 1 or G.surfaces[id - 100]) G.onto = id == 1 and 0 or id end
N["ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS"] = function(e, x, y, z) assert(e == PHONE) return x, y, z end
N["GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD"] = function(x, _, z, a, b) ffi.cast("float*", a)[0] = 0.5 + x * 3 ffi.cast("float*", b)[0] = 0.5 - z * 5 return true end
N["SPRITE"] = function(key, hash, x, y, w, b, turn, r, g, bl, a, u1, v1, u2, v2)
	assert(r >= 0 and r <= 255 and a >= 0 and a <= 255 and x == x and w > 0 and b > 0)
	table.insert(G.onto ~= 0 and G.glass or G.panel, { "piece", x - w / 2, y - b / 2, w, b, r, g, bl, a / 255, key, hash, u1, v1, u2, v2, turn })
end
N["GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION"] = function(w, b) buffer.writei32(w, 0, 1920) buffer.writei32(b, 0, 1080) end

G.t = 0
local tick, unload
local function trim(e) return e end
vise = {
	mm3_64 = function(s) return "0X" .. s:upper() end, joaat = function() return 7 end,
	log = function(s) assert(#s <= 256) table.insert(G.logs, s) end,
	on_tick = function(f) tick = f end, on_unload = function(f) unload = f end,
	storage = { get = function() return G.stored end, set = function(_, v) G.stored = {} for k, n in pairs(v) do assert(type(n) == "number") G.stored[k] = n end return true end },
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
		phone = { is_open = function() return G.phone and not G.home_lost end,
			app_add = function(id, label) assert(id == "scooter_fam" and label == "Scooter Fam") if not G.phone then return nil, "unavailable" end G.tile = 3 return 3 end,
			app_remove = function() G.tile = nil end, overlay_set = function(id, on, label)
				assert(id == 3 and (not on or label == "Scooter Fam"))
				-- As VISE does: a press stops the pages, and one heard under a claim outlasts the first release.
				if on then
					if not G.phone then return false, "unavailable" end
					if not G.claimed then G.claim_serial = G.serial end
					G.claimed = true
				elseif G.claimed then
					G.claimed = false
					if G.claim_serial == G.serial then G.pages_held = false end
				else G.pages_held = false end
				return true
			end,
			screen_state = function() return { home_active = G.phone, native_overlay_busy = G.claimed == true } end, app_poll = function(id) if G.pressed then G.pressed = false G.serial, G.pages_held = (G.serial or 0) + 1, true return id end end } },
}
package.preload.world_nav = function()
	return { COLORS = { YELLOW = 1, OBJECTIVE = 2 }, BlipTracker = { new = function() return {
		add_coord_blip = function(_, x, y, z, o) assert(o.gps_slot == 2 or o.gps_slot == 3, "a route slot that the game does not have, or that is not ours") G.blips = { { x, y, z } } return 1 end, cleanup = function() G.blips = {} return 0 end, tick = function() end } end } }
end
function start(folder, vise_lib)
	G.folder = folder
	-- VISE 1.1 writes types and += in this file, which LuaJIT does not read. Without them it is the same code.
	local font = assert(io.open(vise_lib .. "/ui_kit_font.luau", "rb"))
	local code = font:read("*a"):gsub("(function [%w_]+%([%w_]+): [%w_]+%): [^\n]+", "%1)"):gsub("([%w_]+) %+= ", "%1 = %1 + ")
	font:close()
	package.preload.ui_kit_font = assert(loadstring(code, "ui_kit_font"))
	package.preload.ui_kit_draw = assert(loadfile(folder .. "/../tests/fake_draw.lua"))
	for _, name in ipairs({ "cat_and_mouse", "phone_tile", "scooterfam_world", "scooterfam_glass", "scooterfam_skill", "scooterfam_art", "scooterfam_screen", "scooterfam_places", "scooterfam_cars" }) do
		package.preload[name] = assert(loadfile(folder .. "/lib/" .. name .. ".luau"))
	end
	assert(loadfile(folder .. "/scooterfam.luau"))()
end
function run(seconds)
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		G.t, G.panel, G.glass = G.t + 0.05, {}, {}
		if not G.phone then G.claimed, G.shown = false, nil end
		if not G.always_off then G.off = {} end
		if G.twice then tick(0.025) tick(0.025) else tick(0.05) end
		assert(G.onto == 0, "drawing was not handed back")
		G.most = math.max(G.most, #G.panel + #G.glass)
	end
end
-- A button that only the game hears, as the keyboard is with a controller plugged in.
function game_tap(a) G.control = { [a] = true } run(0.1) G.control = nil run(0.15) end
function key_tap(k) G.keys[k] = true run(0.1) G.keys[k] = nil run(0.15) end
function tap(name) G.pad[name] = true run(0.1) G.pad[name] = nil run(0.1) end
function stop(reason) unload(reason) end
function open_app() G.phone = true run(1.5) G.pressed = true run(2.2) end
function close_app() tap("B") run(0.5) G.phone = false run(1.2) end
-- Presses the row of the open app that has this text.
function choose(n) for _ = 2, n do tap("DPAD_DOWN") end tap("A") end
function count_cars(what) local n = 0 for _, c in pairs(G.cars) do if (what == nil) or (c.key == "0XEBOOST") == (what == "scooter") then n = n + 1 end end return n end
function find(what) for id, c in pairs(G.cars) do if (c.key == "0XEBOOST") == (what == "scooter") and c.ours then return id, c end end end
function said(what) for _, n in ipairs(G.notes) do if n:find(what, 1, true) then return n end end end
function logged(what) for _, n in ipairs(G.logs) do if n:find(what, 1, true) then return n end end end
function dump(list) local out = {} for i, p in ipairs(list) do local row = {} for n = 1, #p do row[n] = tostring(p[n]):gsub("%s", "_") end out[i] = table.concat(row, " ") end return table.concat(out, "\n") end
