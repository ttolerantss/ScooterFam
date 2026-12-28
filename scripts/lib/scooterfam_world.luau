-- Scooter Fam: cars, scooters and the helmet. This file belongs in scripts/lib.
--
-- Finding what is around a spot (a list the game fills with all that is in a box) is the way of Patchbay by abyssalcurse,
-- and changing clothes through an outfit collection is the way of VISE's wardrobe library by letilav0. Both MIT: THIRD_PARTY.md.

local World = { scooter = nil, paint = true }
local kit
local SCOOTER = "eboost" -- the game's stand-up electric scooter, "FAN-E"
local NONE = string.rep("\0", 16)
local floor, sin, cos, sqrt = math.floor, math.sin, math.cos, math.sqrt

-- given: call, clock, log, and trying, which is told true before the first scooter is painted and false when that went well
World.start = function(given) kit = given end

function World.alive(ent)
	if ent == nil or ent == NONE or not vise.native.handle_valid(ent) then return false end
	local ok, yes = kit.call("ENTITY::DOES_ENTITY_EXIST", "h->b", ent)
	return ok and yes == true
end

function World.player()
	local ok, me = kit.call("PLAYER::PLAYER_PED_ID", "->h")
	if ok and World.alive(me) then return me end
	return nil
end

function World.at(ent)
	local ok, x, y, z = kit.call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ent, true)
	if ok and type(z) == "number" then return x, y, z end
	return nil
end

local function heading(ent)
	local ok, h = kit.call("ENTITY::GET_ENTITY_HEADING", "h->f32", ent)
	return ok and type(h) == "number" and h or 0
end

-- The vehicle somebody sits in or stands on, or nil.
function World.riding(ped)
	local ok, inside = kit.call("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", ped, false)
	if not ok or inside ~= true then return nil end
	local ok2, car = kit.call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
	if ok2 and World.alive(car) then return car end
	return nil
end

function World.far(a, b)
	local x, y = World.at(a)
	local u, v = World.at(b)
	if x == nil or u == nil then return 1e9 end
	return sqrt((x - u) ^ 2 + (y - v) ^ 2)
end

-- A point beside something: right, ahead and up of it, in metres.
function World.beside(ent, right, ahead, up)
	local x, y, z = World.at(ent)
	if x == nil then return nil end
	local h = heading(ent)
	return x + cos(h) * right - sin(h) * ahead, y + sin(h) * right + cos(h) * ahead, z + (up or 0), h
end

---------------------------------------------------------------- making cars

local set, swapped = nil, false

-- All vehicles in a box around a spot.
local function around(x, y, z, side)
	if set == nil then
		local ok, id = kit.call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
		if not ok or type(id) ~= "number" or id == 0 then return nil end
		set = id
	end
	local ok, box = kit.call("VOLUME::_CREATE_VOLUME_BY_HASH", "u32,v3,v3,v3->i32", vise.joaat("volbox"), x, y, z, 0, 0, 0, side, side, 12)
	if not ok or type(box) ~= "number" or box == 0 then return nil end
	kit.call("ITEMSETS::_CLEAR_ITEMSET", "i32->", set)
	local ok2, many = kit.call("0xD0BFF476779E8E5E", "i32,i32,i32->i32", box, set, 2)
	kit.call("VOLUME::DELETE_VOLUME", "i32->", box)
	if not ok2 or type(many) ~= "number" then return nil end
	many = math.min(many, 40)
	local out, got = {}, 0
	for i = 0, many - 1 do
		local a, b = i, set
		if swapped then a, b = b, a end
		local ok3, item = kit.call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", a, b)
		if ok3 and type(item) == "number" and item ~= 0 and item ~= -1 then
			local ok4, ent = kit.call("0x2B1050F111FB3F50", "i32->h", item)
			if ok4 and World.alive(ent) then
				got = got + 1
				local ok5, car = kit.call("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", ent)
				if ok5 and car == true then table.insert(out, ent) end
			end
		end
	end
	if many > 0 and got == 0 then swapped = not swapped end -- the two values the other way round, next time
	return out
end

World.around = around

-- Whether a vehicle stands on a spot. nil: it cannot be told.
function World.taken(x, y, z)
	local cars = around(x, y, z, 14)
	if cars == nil then return nil end
	for _, ent in ipairs(cars) do
		local u, v = World.at(ent)
		if u ~= nil and (u - x) ^ 2 + (v - y) ^ 2 < 2.6 ^ 2 then return true end
	end
	return false
end

-- Asks for a vehicle. done(ent) or done(nil, why) comes some ticks later. Returns a function that calls it off.
local orders, leaving = {}, {}

-- Whether it is one of ours already.
local function known(ent)
	if ent == World.scooter then return true end
	for _, l in ipairs(leaving) do if l.ent == ent then return true end end
	return false
end

function World.order(model, x, y, z, h, done)
	local o = { model = model, key = vise.mm3_64(model), x = x, y = y, z = z, h = h, done = done, step = "ask", since = kit.clock(), look = 0 }
	table.insert(orders, o)
	return function() o.off = true end
end

local function finish(o, ent, why)
	o.over = true
	kit.call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", o.key)
	if ent == nil then kit.log(o.model .. ": " .. why) end
	if o.off then
		if ent ~= nil then World.delete(ent) end
	else
		o.done(ent, why)
	end
end

local function serve(o)
	local now = kit.clock()
	if o.off and o.step ~= "find" then
		o.over = true
	elseif o.step == "ask" then
		local ok, known = kit.call("STREAMING::IS_MODEL_VALID", "u64->b", o.key)
		if not ok or known ~= true then return finish(o, nil, "is not in this game") end
		if not kit.call("STREAMING::REQUEST_MODEL", "u64->", o.key) then return finish(o, nil, "cannot be loaded") end
		o.step, o.since = "load", now
	elseif o.step == "load" then
		local ok, there = kit.call("STREAMING::HAS_MODEL_LOADED", "u64->b", o.key)
		if ok and there == true then
			local before = around(o.x, o.y, o.z, 24)
			if before == nil then return finish(o, nil, "could not be looked for") end
			o.old = {}
			for _, ent in ipairs(before) do o.old[ent] = true end
			local ok2, made = kit.call("VISE::_CREATE_VEHICLE", "u64,v3,f32->i32", o.key, o.x, o.y, o.z + 0.4, o.h)
			if not ok2 or made == -1 then return finish(o, nil, "was refused") end
			if made == 1 then o.step, o.since = "find", now end
		elseif now - o.since > 8 then finish(o, nil, "did not load") end
	elseif now >= o.look then
		o.look = now + 0.2
		-- The call gives no handle: ours is the nearest one of the model that was not there before. Traffic may bring another.
		local best, near = nil, 6
		for _, ent in ipairs(around(o.x, o.y, o.z, 24) or {}) do
			if not o.old[ent] and not known(ent) then
				local ok, model = kit.call("ENTITY::GET_ENTITY_MODEL", "h->u64", ent)
				local u, v = World.at(ent)
				if ok and u ~= nil and string.upper(tostring(model)) == string.upper(o.key) then
					local far = sqrt((u - o.x) ^ 2 + (v - o.y) ^ 2)
					if far < near then best, near = ent, far end
				end
			end
		end
		if best ~= nil then
			kit.call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", best, true, true)
			kit.call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", best, true, 0, true)
			return finish(o, best)
		end
		if now - o.since > 6 then finish(o, nil, "did not turn up") end
	end
end

---------------------------------------------------------------- letting go of cars

function World.delete(ent)
	if not World.alive(ent) then return end
	kit.call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", ent, true, true)
	local b = buffer.create(16)
	buffer.writestring(b, 0, ent)
	kit.call("ENTITY::DELETE_ENTITY", "buf->", b)
end

-- Left behind: it goes once you are away from it and do not see it, as if somebody picked it up.
function World.leave(ent, metres)
	if World.scooter == ent then World.scooter = nil end
	if ent ~= nil then table.insert(leaving, { ent = ent, metres = metres }) end
end

local function sweep(me)
	local mine = World.riding(me)
	for i = #leaving, 1, -1 do
		local l = leaving[i]
		if not World.alive(l.ent) then
			table.remove(leaving, i)
		elseif l.ent ~= mine then
			local far = World.far(me, l.ent)
			local ok, seen = kit.call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", l.ent)
			if far > l.metres * 4 or far > l.metres and ok and seen ~= true then
				World.delete(l.ent)
				table.remove(leaving, i)
			end
		end
	end
end

-- When the script goes there is no later: everything but what you sit in goes now.
function World.clear()
	local me = World.player()
	local mine = me ~= nil and World.riding(me) or nil
	for _, o in ipairs(orders) do o.off = true end
	World.leave(World.scooter, 0)
	for _, l in ipairs(leaving) do if l.ent ~= mine then World.delete(l.ent) end end
	leaving = {}
end

---------------------------------------------------------------- how the scooter looks

-- The game has no Scooter Bros scooter: its electric scooters are made for the rental brands Zoot, Blast and Cellerica. So ours gets
-- the look the shops sell, without the brand, in the paints nearest to the app's teal and black. The paints are parts of the vehicle,
-- one for each of its four paint slots, and a part goes on once the one in its slot is off. The way is that of Kerosene (MIT).
local LOOK = 0x5D6ECA10
local OFF = { 0x3A6BE446, 0xC6F36797, 0x10E76CF8, 0x96322EB7, joaat = "cmn_paint4_colour_black" } -- the Cellerica stickers, and the look's own paints
local ON = { 0xC8F9DE8D, 0xF4C66348, 0xDF241E6F, 0x715FD87B } -- teal, black, teal, black
local dressing = {}

local function dress(ent) if World.paint then table.insert(dressing, { ent = ent, step = 1, at = kit.clock() + 0.3 }) end end

local function tend_dress()
	if World.painted_at ~= nil and kit.clock() - World.painted_at > 5 then
		World.painted_at = nil
		kit.trying(false)
	end
	local d = dressing[1]
	if d == nil or kit.clock() < d.at then return end
	if not World.alive(d.ent) then return table.remove(dressing, 1) end
	if d.step == 1 then
		if not World.painted then
			World.painted, World.painted_at = true, kit.clock()
			kit.trying(true)
		end
		kit.call("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32->", d.ent, LOOK)
	elseif d.step == 2 then
		for _, item in ipairs(OFF) do kit.call("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32->", d.ent, item) end
		kit.call("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32->", d.ent, vise.joaat(OFF.joaat))
	else
		for _, item in ipairs(ON) do kit.call("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", d.ent, item, false) end
		return table.remove(dressing, 1)
	end
	d.step, d.at = d.step + 1, kit.clock() + 0.4
end

---------------------------------------------------------------- how a special car looks

-- Puts one of the game's ready-made looks on a car. done() once the parts had time to change.
-- Marked in the saved data each time, so that a look the game does not survive is the last one.
local looks = {}
World.looks = true
function World.look(ent, look, done)
	table.insert(looks, { ent = ent, look = look, done = done, at = kit.clock() + 0.5 })
end

local function tend_looks()
	local l = looks[1]
	if l == nil or kit.clock() < l.at then return end
	if not l.on and World.looks and World.alive(l.ent) then
		l.on, l.at = true, kit.clock() + 1.5
		kit.trying_look(true)
		kit.call("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32->", l.ent, l.look)
		return
	end
	table.remove(looks, 1)
	if l.on then kit.trying_look(false) end
	if World.alive(l.ent) then l.done() end
end

---------------------------------------------------------------- what the scooter does

-- What the points are counted from, or nil when you are not on your scooter.
local passed, look_close = {}, 0
function World.ride(me)
	local on = World.riding(me)
	local ok, fell = kit.call("PED::IS_PED_RAGDOLL", "h->b", me)
	local s = { riding = on ~= nil and on == World.scooter, fell = ok and fell == true, air = false, speed = 0, heading = 0, close = false }
	if not s.riding then return s end
	local ok1, up = kit.call("ENTITY::IS_ENTITY_IN_AIR", "h->b", on)
	local ok2, speed = kit.call("ENTITY::GET_ENTITY_SPEED", "h->f32", on)
	s.air, s.speed, s.heading = ok1 and up == true, ok2 and type(speed) == "number" and speed or 0, heading(on)
	-- Traffic that goes past, near enough to feel it. Looked for five times a second.
	local now = kit.clock()
	if s.speed > 4 and now >= look_close then
		look_close = now + 0.2
		local x, y, z = World.at(on)
		for _, ent in ipairs(x ~= nil and World.around(x, y, z, 9) or {}) do
			if ent ~= on and World.far(on, ent) < 2.6 and now - (passed[ent] or -99) > 10 then
				local ok3, its = kit.call("ENTITY::GET_ENTITY_SPEED", "h->f32", ent)
				if ok3 and type(its) == "number" and its > 5 then
					local ok4, hit = kit.call("ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING", "h->b", on)
					passed[ent] = now
					s.close = s.close or not (ok4 and hit == true)
				end
			end
		end
		for ent, at in pairs(passed) do if now - at > 20 then passed[ent] = nil end end
	end
	return s
end

---------------------------------------------------------------- the scooter in the car

-- A scooter for you, beside where you stand.
function World.bring_scooter(done)
	local me = World.player()
	if me == nil or World.riding(me) ~= nil then return false end
	local x, y, z, h = World.beside(me, 1.3, 0.6, -0.9)
	if x == nil then return false end
	World.order(SCOOTER, x, y, z, h, function(ent, why)
		if ent ~= nil then
			World.leave(World.scooter, 25)
			World.scooter = ent
			dress(ent)
		end
		if done then done(ent, why) end
	end)
	return true
end

local function size(ent)
	local ok, key = kit.call("ENTITY::GET_ENTITY_MODEL", "h->u64", ent)
	local lo, hi = buffer.create(64), buffer.create(64)
	if not ok or not kit.call("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", key, lo, hi) then return nil end
	-- A vector takes 8 bytes for each number, or 4: the one that gives the size of a car is right.
	for _, step in ipairs({ 8, 4 }) do
		local back, front = buffer.readf32(lo, step), buffer.readf32(hi, step)
		if back < -1 and back > -6 and front > 1 and front < 6 then return back end
	end
	return nil
end

-- How far the back of the car is behind its middle.
function World.back_of(car)
	return size(car) or -2.4
end

-- Where the scooter lies in the car: right, ahead, up, and its turn in radians (the game's scripts give radians, order 2).
local HALF = math.pi / 2
local PLACES = {
	trunk = function(back) return 0, back + 0.75, 0.25, 0, HALF, HALF end, -- on its side, across the car
	bed = function(back) return 0, back + 1.0, 0.45, 0, HALF, HALF end,
	van = function(back) return 0, back + 1.0, 0.15, 0, 0, 0 end, -- standing, the way the car looks
}

-- Puts a scooter into the car. done(ent) or done(nil).
function World.stash_scooter(car, stash, done)
	local x, y, z, h = World.beside(car, 0, World.back_of(car) - 2.2, 0)
	if x == nil then return done(nil) end
	return World.order(SCOOTER, x, y, z, h, function(ent)
		if ent == nil or not World.alive(car) then
			if ent ~= nil then World.delete(ent) end
			return done(nil)
		end
		local a, b, c, p, r, w = PLACES[stash](World.back_of(car))
		kit.call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", ent, false, false, false)
		kit.call("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", ent, car, 0, a, b, c, p, r, w, false, false, false, false, 2)
		dress(ent)
		done(ent)
	end)
end

-- Takes it out: it stands behind the car, and is yours.
function World.unstash_scooter(car, ent)
	if not World.alive(ent) then return false end
	local x, y, z, h = World.beside(car, 0.9, World.back_of(car) - 1.2, 0)
	if x == nil then return false end
	kit.call("ENTITY::DETACH_ENTITY", "h,b,b->", ent, false, false)
	kit.call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ent, x, y, z + 0.2, false, true, true, -1)
	kit.call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ent, h + math.pi)
	kit.call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", ent, true, true, false)
	kit.call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", ent, true, 0, true)
	World.leave(World.scooter, 25)
	World.scooter = ent
	return true
end

function World.lid(car, open)
	if open then
		for _, door in ipairs(car.stash == "van" and { 2, 3 } or { 5 }) do kit.call("VEHICLE::SET_VEHICLE_DOOR_OPEN", "h,i32,b,b->", car.ent, door, false, false) end
	end
end

---------------------------------------------------------------- the helmet

-- The Scooter Bros helmet is taken from a Scooter Bros worker: one is made out of sight, what is on their head is read, and they are
-- sent away again. If that does not work it is a plain scooter helmet ("Motor Helmet 3": style and item). Both its styles were seen
-- in the game to be black.
local STYLES, HELMETS = { "0x44E21C90", "0x82350D8C" }, { male = "D18B497C", female = "E0FB4903" }
local WORKERS = { male = "s_m_x_aa_scooterbros_00", female = "s_f_x_aa_scooterbros_00" }
local ON_HEAD = { D18B497C = true, E0FB4903 = true, F5307F75 = true, ["66E7626A"] = true } -- helmets known by their number
local TAGS = { "helmets", "helmet", "hats" }
local wear, worker = nil, nil
World.workers = true

local function release(c) if c ~= nil then kit.call("MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", c) end end

local function collection(ped, add)
	local ok, c = kit.call("MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
	if not ok or type(c) ~= "number" or c == 0 or c % 65536 == 65535 then return nil end
	local ok2, copied = kit.call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,u32->b", ped, c)
	local fine = ok2 and copied == true
	for _, item in ipairs(add or {}) do
		local ok3, put = kit.call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "u32,u64->b", c, item)
		fine = fine and ok3 and put == true
	end
	if fine then
		local ok4, loads = kit.call("VISE::_LOAD_OUTFIT_COLLECTION", "u32->b", c)
		fine = ok4 and loads == true
	end
	if fine then return c end
	release(c)
	return nil
end

-- What can be put on a person, once it is loaded.
local function ready(c)
	local ok, look = kit.call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "u32->h", c)
	if not ok or look == nil or look == NONE or look == 0 then return nil end
	local ok2, there = kit.call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", look)
	return ok2 and there == true and look or nil
end

local function put_on(ped, look)
	local ok, yes = kit.call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, look, false)
	return ok and yes ~= false
end

-- Whether a piece of clothing goes on the head. The game does not list what a piece is, but it can take out those of a kind.
local function on_head(item)
	if ON_HEAD[string.sub(item, -8)] then return true end
	local ok, c = kit.call("MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
	if not ok or type(c) ~= "number" or c == 0 or c % 65536 == 65535 then return false end
	local ok2, put = kit.call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "u32,u64->b", c, item)
	local yes = false
	for _, tag in ipairs(TAGS) do
		if yes or not ok2 or put ~= true then break end
		local ok3, out = kit.call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "u32,u32->b", c, vise.joaat(tag))
		yes = ok3 and out == true
	end
	release(c)
	return yes
end

-- All that somebody wears.
local function worn(ped)
	local ok, c = kit.call("MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
	if not ok or type(c) ~= "number" or c == 0 or c % 65536 == 65535 then return {} end
	local out = {}
	local ok2, copied = kit.call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,u32->b", ped, c)
	for i = 0, ok2 and copied == true and 99 or -1 do
		local ok3, item = kit.call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", c, i)
		if not ok3 or type(item) ~= "string" or tonumber(string.sub(item, 3), 16) == 0 then break end
		table.insert(out, "0x" .. string.upper(string.sub(item, 3)))
	end
	release(c)
	return out
end

-- The worker nearest to a spot.
local function worker_at(x, y, z, key)
	local b = buffer.create(16)
	local ok, found = kit.call("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", x, y, z, 6, true, true, b, false, false, false, false)
	if not ok or found ~= true then return nil end
	local ped = buffer.readstring(b, 0, 16)
	if not World.alive(ped) or ped == World.player() then return nil end
	local ok2, model = kit.call("ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
	return ok2 and string.upper(tostring(model)) == string.upper(key) and ped or nil
end

local function send_away()
	local w = worker
	worker = nil
	if w == nil then return end
	if w.ped ~= nil and w.ours then World.delete(w.ped) end
	-- One that was asked for and has not come yet must not be left standing there.
	if w.step == "find" then w.step, w.over = "late", kit.clock() + 10 World.late = w end
	kit.call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", w.key)
end

local put_on_helmet

local function plain(why)
	kit.log("no worker's helmet: " .. why)
	send_away()
	kit.trying_worker(false)
	put_on_helmet(1)
end

local function tend_worker()
	local l = World.late
	if l ~= nil then
		local ped = worker_at(l.x, l.y, l.z, l.key)
		if ped ~= nil then World.delete(ped) end
		if ped ~= nil or kit.clock() > l.over then World.late = nil end
	end
	local w = worker
	if w == nil or kit.clock() < w.look then return end
	local now = kit.clock()
	w.look = now + 0.2
	if w.step == "load" then
		local ok, there = kit.call("STREAMING::HAS_MODEL_LOADED", "u64->b", w.key)
		if ok and there == true then
			local ok2, made = kit.call("VISE::_CREATE_PED", "u64,v3,f32->i32", w.key, w.x, w.y, w.z, 0)
			if not ok2 or made ~= 1 then return plain("they were refused") end
			w.step, w.since = "find", now
		elseif now - w.since > 8 then plain("they did not load") end
	elseif w.step == "find" then
		w.ped = worker_at(w.x, w.y, w.z, w.key)
		if w.ped ~= nil then
			w.ours, w.step, w.since = true, "read", now
			kit.call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", w.ped, true, true)
			kit.call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", w.ped, false)
		elseif now - w.since > 6 then plain("they did not turn up") end
	elseif w.step == "read" then
		if not World.alive(w.ped) then return plain("they are gone") end
		-- Their clothes come in bit by bit.
		local all, head = worn(w.ped), {}
		if #all ~= w.many then w.many = #all return end
		for _, item in ipairs(all) do if on_head(item) then table.insert(head, item) end end
		if #head == 0 and now - w.since < 3 then return end
		if not World.told_worn then
			World.told_worn = true
			for i = 1, #all, 10 do kit.log("a worker wears " .. string.gsub(table.concat(all, " ", i, math.min(#all, i + 9)), "0x", "")) end
		end
		if #head == 0 then return plain("nothing on their head") end
		kit.log("on their head: " .. table.concat(head, " "))
		w.step = "wait"
		put_on_helmet(0, head)
	elseif wear == nil then -- it could not be put on at all
		send_away()
		kit.trying_worker(false)
	end
end

-- Nothing is bought, given or written to your wardrobe.
function World.helmet_on()
	World.helmet_off()
	local me = World.player()
	if me == nil then return end
	local ok, male = kit.call("PED::IS_PED_MALE", "h->b", me)
	local x, y, z = World.beside(me, 0, -14)
	if not ok then return end
	if not World.workers or x == nil then return put_on_helmet(1) end
	local key = vise.mm3_64(male == true and WORKERS.male or WORKERS.female)
	local ok2, known = kit.call("STREAMING::IS_MODEL_VALID", "u64->b", key)
	if not ok2 or known ~= true or not kit.call("STREAMING::REQUEST_MODEL", "u64->", key) then return put_on_helmet(1) end
	kit.trying_worker(true)
	worker = { key = key, x = x, y = y, z = z, step = "load", since = kit.clock(), look = 0 }
end

-- First what you wear now is kept, whole and loaded. Only then does the helmet go on, so that it can always be undone at once.
-- from: which of the plain ones to begin with, or 0 for the worker's, given in head.
put_on_helmet = function(from, head)
	local me = World.player()
	if me == nil then return end
	local ok, male = kit.call("PED::IS_PED_MALE", "h->b", me)
	if not ok then return end
	local before = collection(me)
	local with, style = nil, from
	while before ~= nil do
		with = collection(me, style == 0 and head or { STYLES[style] .. (male == true and HELMETS.male or HELMETS.female) })
		if with ~= nil or style == #STYLES then break end
		style = style + 1
	end
	if with == nil then
		release(before)
		return kit.log("no helmet: the outfit could not be made")
	end
	wear = { ped = me, before = before, with = with, since = kit.clock(), on = false, style = style }
end

local function tend_helmet()
	if wear == nil or wear.on then return end
	local old, new = ready(wear.before), ready(wear.with)
	if old ~= nil and new ~= nil and World.alive(wear.ped) then
		wear.on = put_on(wear.ped, new)
		kit.log(wear.on and (wear.style == 0 and "the worker's helmet is on" or "helmet on, style " .. wear.style) or "no helmet: the game did not put it on")
		if not wear.on then World.helmet_off() end
		if worker ~= nil then
			send_away()
			kit.trying_worker(false)
		end
	elseif kit.clock() - wear.since > 8 then
		kit.log("no helmet: style " .. wear.style .. " did not load")
		local after = wear.style + 1
		World.helmet_off()
		if after <= #STYLES then put_on_helmet(after) end
	end
end

function World.helmet_off()
	if worker ~= nil then
		send_away()
		kit.trying_worker(false)
	end
	local w = wear
	wear = nil
	if w == nil then return end
	if w.on and World.alive(w.ped) then
		local old = ready(w.before)
		if old ~= nil and put_on(w.ped, old) then kit.log("own clothes back on") else kit.log("your own clothes did not come back: change once in the wardrobe") end
	end
	release(w.with)
	release(w.before)
end

---------------------------------------------------------------- every tick

local swept = 0
function World.tick()
	local o = orders[1]
	if o ~= nil then
		serve(o)
		if o.over then table.remove(orders, 1) end
	end
	tend_worker()
	tend_helmet()
	tend_dress()
	tend_looks()
	if #leaving > 0 and kit.clock() >= swept then
		swept = kit.clock() + 0.5
		local me = World.player()
		if me ~= nil then sweep(me) end
	end
end

-- For the tests.
World.count = function() return #orders, #leaving end
World.wears = function() return wear ~= nil and wear.on end
World.busy = function() return worker ~= nil or World.late ~= nil end

return World
