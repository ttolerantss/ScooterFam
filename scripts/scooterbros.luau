-- SCOOTERBROS RETRIEVAL 0.1.1: go in service, get a parked car assigned, ride there on your scooter, get the car out, bring it in,
-- get paid, take the scooter out of the back, and wait for the next one. For VISE Luau, story mode only.
--
-- The tile "SB Retrieval" on the phone opens the app. Up and down choose, A (Enter) does it, B (Backspace) closes it.
-- Nothing else is on a button: you take the scooter by walking to the back of the car.
-- The loop itself is lib/cat_and_mouse.luau, which other mods can use too. This file only says what happens in it.
--
-- Written in plain Lua on purpose, so that it can be tested outside the game (tests/run_test.py).
-- The tile, putting the phone away and the held-back buttons work as in PROBER, which has them from Patchbay (MIT, see THIRD_PARTY.md).

local Cat = require("cat_and_mouse")
local Draw = require("ui_kit_draw")
local Nav = require("world_nav")
local World = require("scooterbros_world")
local Screen = require("scooterbros_screen")
local Places = require("scooterbros_places")
local Cars = require("scooterbros_cars")

local LABEL = "SB Retrieval" -- the name under the tile. The game's own app is "Scooter Bros"
-- The game has four route slots, 0 to 3, and does not check: 4 crashed it (0.1.0). 0 is the player's waypoint, 1 the missions'.
local GPS_SLOT = 3

-- What a job pays, from the smallest of its kind to the biggest, and what comes with it.
local KINDS = {
	easy = { name = "Street pickup", low = 50, high = 250 },
	odd = { name = "Odd spot", low = 150, high = 500 },
	gang = { name = "Gang hideout", low = 400, high = 900, alarm = true },
	impound = { name = "Police impound", low = 600, high = 1200, stars = 1 },
}
local LEAST = 50

local clock = 0
local save = { jobs = 0, earned = 0 }

local function log(text) vise.log(string.sub("scooterbros: " .. text, 1, 250)) end

local fails = {}
-- A call that fails three times is not used again, and one that faults inside the game never is.
local function call(name, sig, ...)
	if (fails[name] or 0) >= 3 then return false end
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if ok then
		fails[name] = 0
		return true, a, b, c
	end
	local why = tostring(a)
	fails[name] = string.find(why, "internal", 1, true) ~= nil and 3 or (fails[name] or 0) + 1
	log(name .. " failed: " .. why)
	return false
end

World.start({ call = call, clock = function() return clock end, log = log })

local function yes(name, sig, ...)
	local ok, a = call(name, sig, ...)
	return ok and a == true
end

---------------------------------------------------------------- telling you things

local function notice(title, text)
	if type(vise.gameui) ~= "table" or type(vise.gameui.notice) ~= "function" then return end
	pcall(vise.gameui.notice, "tip", title, text, nil, 6)
end

local goal = { id = nil, text = nil }
-- The line that says what to do now. nil takes it away.
local function objective(text)
	if text == goal.text then return end
	if goal.id ~= nil then call("VISE::_CLEAR_OBJECTIVE", "u32->b", goal.id) end
	goal.id, goal.text = nil, text
	if text == nil then return end
	local words = buffer.create(#text + 1)
	buffer.writestring(words, 0, text)
	local ok, id = call("VISE::_SHOW_OBJECTIVE", "buf,i32->u32", words, 0)
	if ok and type(id) == "number" and id > 0 then goal.id = id end
end

local blips = Nav.BlipTracker.new()
local function route(x, y, z)
	blips:cleanup()
	if x ~= nil then blips:add_coord_blip(x, y, z, { color = Nav.COLORS.YELLOW, gps_slot = GPS_SLOT, gps_color = Nav.COLORS.OBJECTIVE }) end
end

---------------------------------------------------------------- the jobs

for _, list in pairs({ Places.pickups, Places.dropoffs }) do
	for _, p in ipairs(list) do p.x, p.y, p.z = p.bays[1][1], p.bays[1][2], p.bays[1][3] end
end

local random = math.random

-- Which car: the bigger the job, the dearer.
local function pick_car(kind)
	local grade = kind == "easy" and random(1, 2) or kind == "odd" and random(1, 3) or random(2, 3)
	local list = {}
	for _, c in ipairs(Cars) do if c.grade == grade then table.insert(list, c) end end
	return list[random(1, #list)]
end

local function assign(shift)
	local me = World.player()
	local x, y = nil, nil
	if me ~= nil then x, y = World.at(me) end
	if x == nil then return nil, "Nobody is played" end
	local from = Cat.pick_near(Places.pickups, x, y, shift.recent, 8, 80, random)
	local to = Cat.pick_near(Places.dropoffs, from.x, from.y, nil, 4, 500, random)
	local kind, car = KINDS[from.kind], pick_car(from.kind)
	local way = Cat.distance(from.x, from.y, to.x, to.y)
	local share = 0.6 * math.min(way / 4000, 1) + 0.4 * (car.grade - 1) / 2
	local pay = Cat.pay_for(kind.low, kind.high, share)
	return { number = from.number, from = from, to = to, kind = kind, model = car, pay = pay, full = pay }
end

local shift

local function wanted(me)
	local ok, stars = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me)
	return ok and type(stars) == "number" and stars or 0
end

local function health(car)
	local ok, n = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", car)
	return ok and type(n) == "number" and n == n and n or nil
end

-- The car of a job, or why there is none any more.
local function lost(job)
	if not World.alive(job.car.ent) then return "The car is gone" end
	if yes("ENTITY::IS_ENTITY_DEAD", "h->b", job.car.ent) then return "The car was wrecked" end
	return nil
end

-- Asks for the car at the next bay of the place that is free.
local function park(job)
	job.bay = (job.bay or 0) + 1
	local bay = job.from.bays[job.bay]
	if bay == nil then
		job.none = true
		return
	end
	if World.taken(bay[1], bay[2], bay[3]) == true then return park(job) end
	job.asked = true
	local off
	off = shift:own(World.order(job.model.model, bay[1], bay[2], bay[3], bay[4], function(ent)
		off()
		job.asked = false
		if ent == nil then return end
		job.car = { ent = ent, stash = job.model.stash, name = job.model.name }
		job.start = health(ent)
		call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", ent, 1) -- open: the owner sent the key
		shift:own(function() World.leave(ent, 60) end)
		route(bay[1], bay[2], bay[3])
	end))
end

local function hide_scooter(job)
	if job.stashed ~= nil then return World.delete(job.stashed) end
end

local function stash(job)
	if job.stash_asked then return end
	job.stash_asked = true
	local off = World.stash_scooter(job.car.ent, job.car.stash, function(ent) job.stashed, job.stash_none = ent, ent == nil end)
	shift:own(function()
		if off then off() end
		if World.scooter ~= job.stashed then hide_scooter(job) end
	end)
end

local STEPS = {
	{ -- to the place with the number
		id = "go",
		text = function(job) return string.format("Go to job place %d: %s", job.number, job.from.name) end,
		short = function(job) return "Go to job place " .. job.number end,
		enter = function(job)
			route(job.from.x, job.from.y, job.from.z)
			shift:own(function() route() end)
		end,
		tick = function(job)
			local me = World.player()
			local x, y = nil, nil
			if me ~= nil then x, y = World.at(me) end
			if x == nil then return nil end
			local far = Cat.distance(x, y, job.from.x, job.from.y)
			if job.none then return "fail", "The car was already gone" end
			if job.car == nil then
				-- Near enough for the ground to be there, too far to see it appear.
				if far < 110 and not job.asked then park(job) end
				return nil
			end
			local why = lost(job)
			if why then return "fail", why end
			return far < 45 and "next" or nil
		end,
	},
	{ -- into the car
		id = "get",
		text = function(job) return "Get in the " .. job.model.name end,
		short = function() return "Get in the car" end,
		tick = function(job)
			local why = lost(job)
			if why then return "fail", why end
			local me = World.player()
			if me == nil then return nil end
			if World.riding(me) == job.car.ent then return "next" end
			return World.far(me, job.car.ent) > 400 and "fail" or nil, "You left the car behind"
		end,
	},
	{ -- out of there, and to the drop-off
		id = "deliver", pays = true,
		text = function(job) return job.hot and "Lose the cops" or string.format("Bring the %s to %s", job.model.name, job.to.name) end,
		short = function(job) return job.hot and "Lose the cops" or "Bring the car in" end,
		enter = function(job)
			route(job.to.x, job.to.y, job.to.z)
			if job.kind.alarm then
				call("VEHICLE::SET_VEHICLE_ALARM", "h,b->", job.car.ent, true)
				call("VEHICLE::START_VEHICLE_ALARM", "h->", job.car.ent)
			end
			if job.car.stash ~= "trunk" then stash(job) end
			job.out_x, job.out_y = World.at(job.car.ent)
		end,
		tick = function(job)
			local why = lost(job)
			if why then return "fail", why end
			local me = World.player()
			if me == nil then return nil end
			local x, y = World.at(job.car.ent)
			local gone = Cat.distance(x, y, job.out_x, job.out_y)
			if gone > 25 and not job.away then
				job.away = true
				-- The one you came on stays behind, and somebody picks it up.
				if World.scooter ~= nil then World.leave(World.scooter, 35) end
				if job.kind.stars and wanted(me) == 0 then call("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", me, job.kind.stars) end
			end
			job.hot = wanted(me) > 0
			local inside = World.riding(me) == job.car.ent
			if not inside and World.far(me, job.car.ent) > 250 then return "fail", "You left the car behind" end
			local ok, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", job.car.ent)
			if not inside or job.hot or not ok or speed > 0.6 or Cat.distance(x, y, job.to.x, job.to.y) > 14 then return nil end
			-- Dents cost up to half, but never less than the least.
			local now = health(job.car.ent)
			if now ~= nil and job.start ~= nil and job.start > 0 then
				local whole = math.max(0, math.min(1, now / job.start))
				job.pay = math.max(LEAST, math.floor(job.full * (0.5 + 0.5 * whole) / 10 + 0.5) * 10)
			end
			return "next"
		end,
	},
	{ -- the scooter out of the back
		id = "scooter",
		text = function() return "Get out and take your scooter from the back" end,
		short = function() return "Scooter is in the back" end,
		enter = function(job)
			route()
			World.lid(job.car, true)
			stash(job)
		end,
		tick = function(job)
			local me = World.player()
			if me == nil then return nil end
			-- The job is paid already, so nothing here can spoil it.
			if not World.alive(job.car.ent) or job.time > 90 or World.far(me, job.car.ent) > 60 then return "next" end
			if World.riding(me) ~= nil then return nil end
			if job.stash_none then
				if not job.other then job.other = World.bring_scooter() end
				return job.other and "next" or nil
			end
			if job.stashed == nil then return nil end
			local bx, by = World.beside(job.car.ent, 0, World.back_of(job.car.ent) - 0.7, 0)
			local x, y = World.at(me)
			if Cat.distance(x, y, bx, by) > 1.7 then return nil end
			World.unstash_scooter(job.car.ent, job.stashed)
			return "next"
		end,
	},
}

local played = nil

local function interrupt()
	local me = World.player()
	if me == nil then return nil end -- for a moment between two worlds
	if played == nil then played = me end
	if yes("DLC::GET_IS_LOADING_SCREEN_ACTIVE", "->b") then return "The game was loaded", "service" end
	if me ~= played then return "Somebody else is played now", "service" end
	if yes("ENTITY::IS_ENTITY_DEAD", "h->b", me) then return "You died", "service" end
	if yes("PLAYER::IS_PLAYER_BEING_ARRESTED", "h,b->b", me, true) then return "You were arrested", "service" end
	if yes("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") then return "The story goes first", "service" end
	return nil
end

shift = Cat.new({
	steps = STEPS, assign = assign, interrupt = interrupt, random = random, gap = { 4, 9 }, keep = 10,
	pay = function(amount)
		local ok, given = call("VISE::_BANK_CREDIT", "i64->i64", amount)
		if not ok then error("the bank call failed") end -- nobody knows whether it came: not again
		return type(given) == "number" and given > 0
	end,
	on = {
		service_start = function()
			played = World.player()
			World.helmet_on()
			World.bring_scooter()
			notice("Scooter Bros", "You are in service. A car is on its way to you, or the other way round.")
		end,
		assigned = function(job)
			notice("Job " .. job.number .. ": " .. job.from.name, job.model.name .. ", $" .. job.pay)
			log(string.format("job %d %s, %s to %s, $%d", job.number, job.from.name, job.model.model, job.to.name, job.pay))
		end,
		paid = function(_, amount)
			save.earned = save.earned + amount
			notice("Scooter Bros", "Paid $" .. amount .. ". Take your scooter from the back.")
			log("paid $" .. amount)
		end,
		owed = function(_, amount) log("the bank did not take $" .. amount .. " yet") end,
		failed = function(_, why) notice("Job lost", why) log("job lost: " .. why) end,
		job_end = function(_, kind)
			if kind == "done" then save.jobs = save.jobs + 1 end
			pcall(vise.storage.set, "save", save)
		end,
		service_end = function(why)
			objective(nil)
			World.helmet_off()
			World.leave(World.scooter, 25)
			notice("Scooter Bros", "Off duty: " .. why)
			log("off duty: " .. why)
			played = nil
		end,
		error = function(where, why) log("error in " .. where .. ": " .. why) end,
	},
})

---------------------------------------------------------------- the app

local app = { open = false, since = 0, selected = 1 }

local function money(n) return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end

local function page()
	local job, p = shift.job, { foot = "A Select    B Close", selected = app.selected }
	if not shift:in_service() then
		p.title = "Off duty"
		p.lines = { { "Jobs", "$50 to $1,200" }, { "Cars brought in", tostring(save.jobs) }, { "Earned", money(save.earned), true } }
		p.note = "Cars wait. Bros don't."
		p.rows = { { "Go In Service", do_it = function() shift:start() end } }
		return p
	end
	local rows = {}
	if job == nil then
		p.title = "In service"
		p.lines = { { "This shift", tostring(shift.done) }, { "Lost", tostring(shift.lost) }, { "Earned", money(shift.earned), true } }
		p.note = shift.none and shift.none .. ". Still looking." or "Finding you a car..."
	else
		p.title = "Job " .. job.number
		p.lines = { { "Car", job.model.name }, { "At", job.from.name }, { "To", job.to.name }, { "Kind", job.kind.name }, { "Pay", money(job.pay), true } }
		p.note = shift:step().short(job)
		table.insert(rows, { "Give Up This Job", do_it = function() shift:fail("Given up") end })
	end
	table.insert(rows, { "New Scooter", World.player() == nil or World.riding(World.player()) ~= nil, do_it = function() World.bring_scooter() end })
	table.insert(rows, { "Go Off Duty", do_it = function() shift:stop("see you, Bro") end })
	p.rows = rows
	return p
end

-- What each button is to the game's menus and scripts. From VISE's menu kit (MIT).
local MENU = { UP = { 0x911CB09E, 0x0DC15ADD, 0x6319DB71 }, DOWN = { 0x4403F97F, 0xB1DA5574, 0x05CA7C52 },
	A = { 0x43DBF61F, 0x37933367, 0xC7B5340A }, B = { 0x308588E6, 0x22A3B800, 0x156F7119 } }
local PADS = { UP = "DPAD_UP", DOWN = "DPAD_DOWN", A = "A", B = "B" }
local KEYS = { UP = "UP", DOWN = "DOWN", A = "ENTER", B = "BACKSPACE" }
-- What the same buttons do on foot: phone, radar, holster, sprint, jump, crouch, hit, reload. Held back while the app is open.
-- The list is Patchbay's, by way of PROBER.
local HELD = { 0x4CF871D0, 0xBD38566B, 0x0F39B3D4, 0x972F8D1E, 0xE8342FF2, 0x580C4473, 0xF1301666, 0xD9D0E1C0, 0x8FFC75D6, 0xCEFD9220,
	0xDB096B85, 0xB2F377E8, 0x215BD5F2, 0x72C288E6, 0xE30CD707, 0x424BD2D2, 0x26A18F47, 0xD5D78128, 0xC70BFBB8, 0xADEAF48C, 0x4D437B2C, 0x98F5E04C,
	0xE7172434, 0x74DBAFDD, 0x3E99917E, 0xFEDBB790, 0x702C0B91 }

local was = {}
local function press(name)
	local down = vise.input.is_down(KEYS[name]) == true or type(vise.input.pad_is_down) == "function" and vise.input.pad_is_down(PADS[name]) == true
	if not down then
		for _, action in ipairs(MENU[name]) do
			if yes("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, action) then down = true break end
		end
	end
	local new = down and was[name] == false
	was[name] = down
	return new
end

local function phone_open()
	if type(vise.gameui) ~= "table" or type(vise.gameui.phone) ~= "table" then return false end
	local ok, open = pcall(vise.gameui.phone.is_open)
	return ok and open == true
end

local function size()
	local w, h = buffer.create(4), buffer.create(4)
	if call("GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION", "buf,buf->", w, h) then
		local a, b = buffer.readi32(w, 0), buffer.readi32(h, 0)
		if a > 0 and b > 0 then Draw.set_screen(a, b) end
	end
end

local function close()
	app.open, was = false, {}
	app.rest = clock + 0.25 -- the button that closed it must not do anything in the game
end

local function hold_back()
	for _, action in ipairs(HELD) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
end

local function run_app(dt)
	if not app.open then
		if app.rest ~= nil then
			hold_back()
			if clock > app.rest then app.rest = nil end
		end
		return
	end
	if phone_open() then return close() end -- the game's phone was taken out over it
	hold_back()
	local up, down, go, back = press("UP"), press("DOWN"), press("A"), press("B")
	local p, splash = page(), clock - app.since < 0.9
	if not splash then
		if up then app.selected = app.selected - 1 elseif down then app.selected = app.selected + 1 end
		app.selected = (app.selected - 1) % #p.rows + 1
		p.selected = app.selected
		if go and not p.rows[app.selected][2] then
			p.rows[app.selected].do_it()
			app.selected = 1
			p = page()
			if shift:in_service() and shift.job == nil and app.was_off then close() end -- off you go
		end
	end
	app.was_off = not shift:in_service()
	if back then close() end
	if not app.open then return end
	size()
	Draw.begin_frame(dt)
	local x, y = Draw.width() - Screen.W - 90, Draw.height() - Screen.H - 90
	if splash then Screen.splash(Draw, x, y) else Screen.page(Draw, x, y, p) end
	Draw.end_frame()
end

-- The tile. When it is pressed the phone goes first: back, held for a few frames as a finger does, is what closed it in PROBER's tests.
local tile = { wait = 2, key = nil, id = nil, asked = nil, why = "" }

local function run_tile(dt)
	local phone = type(vise.gameui) == "table" and vise.gameui.phone or nil
	if type(phone) ~= "table" then return end
	if tile.asked ~= nil then
		local past = clock - tile.asked
		if not phone_open() then
			if past < 0.3 then return end
			tile.asked = nil
			app.open, app.since, app.selected, app.was_off, was = true, clock, 1, not shift:in_service(), {}
			return
		end
		if past >= 0.25 and past < 0.4 or past >= 1.6 and past < 1.75 then
			for _, action in ipairs(MENU.B) do call("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, action, 1.0) end
		elseif past > 3 and not tile.said then
			tile.said = true
			notice("Scooter Bros", "Put your phone away to open the app.")
		elseif past > 15 then
			tile.asked = nil
		end
		return
	end
	if tile.id ~= nil then
		local ok, pressed, why = pcall(phone.app_poll, tile.id)
		if ok and pressed == tile.id then tile.asked, tile.said = clock, false end
		if ok and why == "not_found" then tile.id = nil end
		return
	end
	tile.wait = tile.wait - dt
	if tile.wait > 0 then return end
	tile.wait = phone_open() and 1 or 5
	if tile.key == nil then
		local ok, key, why = pcall(vise.gameui.picture_load, "scooterbros/tile.png", "scooterbros_tile")
		if not ok or type(key) ~= "string" then
			if tile.why ~= "icon" then log("no icon: " .. tostring(why or key)) end
			tile.why = "icon"
			return
		end
		tile.key = key
	end
	local ok, id, why = pcall(phone.app_add, "scooterbros_retrieval", LABEL, tile.key)
	if ok and type(id) == "number" then
		tile.id = id
		log("phone tile added")
	elseif tile.why ~= tostring(why or id) then
		tile.why = tostring(why or id)
		log("phone tile: waiting for the phone (" .. tile.why .. ")")
	end
end

---------------------------------------------------------------- every tick

do
	local ok, kept = pcall(vise.storage.get, "save")
	if ok and type(kept) == "table" then
		for k in pairs(save) do if type(kept[k]) == "number" and kept[k] == kept[k] then save[k] = kept[k] end end
	end
end

vise.on_tick(function(dt)
	clock = clock + dt
	run_tile(dt)
	shift:tick(dt)
	World.tick()
	objective(shift:text())
	blips:tick()
	run_app(dt)
end)

vise.on_unload(function(reason)
	if reason == "shutdown" then return end
	shift:stop("the mod was reloaded")
	World.clear()
	blips:cleanup()
	if tile.id ~= nil then pcall(vise.gameui.phone.app_remove, tile.id) end
end)

log("0.1.1 ready: " .. #Places.pickups .. " job places, " .. #Places.dropoffs .. " drop-offs, " .. #Cars .. " cars")
