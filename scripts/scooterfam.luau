-- SCOOTER FAM 0.1.0: go in service, get a parked car assigned, ride there on your scooter, get the car out, bring it in,
-- get paid, take the scooter out of the back, and wait for the next one. Tricks on the way and a whole car make your rating.
-- For VISE Luau, story mode only.
--
-- The tile "Scooter Fam" opens the app on the phone in your hand. Up and down choose, A (Shift or Enter) does it, B (R or Backspace) closes it.
-- Nothing else is on a button: you take the scooter by walking to the back of the car.
-- The loop itself is lib/cat_and_mouse.luau, which other mods can use too. This file only says what happens in it.
--
-- Written in plain Lua on purpose, so that it can be tested outside the game (tests/run_test.py).
-- The tile, the app on the phone's screen and the held-back buttons work as in Patchbay (MIT, see THIRD_PARTY.md).

local Cat = require("cat_and_mouse")
local Draw = require("ui_kit_draw")
local Nav = require("world_nav")
local World = require("scooterfam_world")
local Glass = require("scooterfam_glass")
local Skill = require("scooterfam_skill")
local Screen = require("scooterfam_screen")
local Places = require("scooterfam_places")
local Cars = require("scooterfam_cars")

local LABEL = "Scooter Fam" -- the name under the tile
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
-- stars and rated: what the rated jobs add up to. try_*: 1 while something is done for the first time, so that a crash is remembered.
local save = { jobs = 0, earned = 0, stars = 0, rated = 0, best = 0, try_glass = 0, try_paint = 0, no_glass = 0, no_paint = 0, try_worker = 0, no_worker = 0 }

local function write_save() pcall(vise.storage.set, "save", save) end

local function log(text) vise.log(string.sub("scooterfam: " .. text, 1, 250)) end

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

local function trying(key)
	return function(on)
		save[key] = on and 1 or 0
		write_save()
	end
end

World.start({ call = call, clock = function() return clock end, log = log, trying = trying("try_paint"), trying_worker = trying("try_worker") })
Glass.start({ call = call, alive = World.alive, player = World.player, clock = function() return clock end, log = log, W = Screen.W, H = Screen.H,
	sprite = Draw.GAME.native, sig = Draw.GAME.sig, most = Draw.GAME.max_per_frame - 30, trying = trying("try_glass") })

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

---------------------------------------------------------------- points and stars

local tricks = { points = 0, shown = nil } -- points: since the last car was brought in

local skill
skill = Skill.new({
	trick = function(name, points, times)
		tricks.shown = { name = name, line = "+" .. points .. (times > 1 and string.format("   x%.2f", times) or ""), at = clock }
	end,
	bank = function(points)
		tricks.points = tricks.points + points
		if points > save.best then save.best = points end
		tricks.shown = { name = tostring(points), line = "points banked", at = clock }
	end,
	bail = function(points)
		tricks.shown = { name = "Bail", line = points > 0 and "-" .. points or "no points", bad = true, at = clock }
	end,
})

-- The last fifty jobs or so weigh the most.
local function rate(stars)
	if save.rated >= 50 then save.stars, save.rated = save.stars * 49 / save.rated, 49 end
	save.stars, save.rated = save.stars + stars, save.rated + 1
	write_save()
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

-- Body and engine, each as the game counts it.
local function health(car)
	local out = {}
	for i, name in ipairs({ "VEHICLE::GET_VEHICLE_BODY_HEALTH", "VEHICLE::GET_VEHICLE_ENGINE_HEALTH" }) do
		local ok, n = call(name, "h->f32", car)
		out[i] = ok and type(n) == "number" and n == n and n or -1
	end
	return out
end

-- What the car is worth now. Counted anew each time, so a repair brings back all that the damage took.
local function look_over(job)
	local now, whole = health(job.car.ent), 1
	for i, start in ipairs(job.start) do
		if start > 0 and (now[i] >= 0 or i == 2) then whole = math.min(whole, now[i] / start) end
	end
	job.hurt = Skill.hurt(whole)
	job.pay = Skill.pay(job.full, job.hurt, LEAST)
	if job.hurt > 0 and not job.told then
		job.told = true
		notice("The car is damaged", "Points and pay go down. Get it repaired to win them back.")
	elseif job.hurt == 0 and job.told then
		job.told = false
		notice("Good as new", "Full pay and points again: $" .. job.pay .. ".")
	end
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
		log(string.format("the car has %.1f body and %.1f engine", job.start[1], job.start[2]))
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
			look_over(job)
			if World.riding(me) == job.car.ent then return "next" end
			return World.far(me, job.car.ent) > 400 and "fail" or nil, "You left the car behind"
		end,
	},
	{ -- out of there, and to the drop-off
		id = "deliver", pays = true,
		text = function(job) return job.hot and "Lose the cops" or string.format("Bring the %s to %s", job.model.name, job.to.name) end,
		away = true, -- with the car, on the way to the drop-off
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
			look_over(job)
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
			job.points = Skill.points(tricks.points, job.hurt)
			job.stars = Skill.stars(job.points)
			tricks.points = 0
			rate(job.stars)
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
			skill:clear()
			tricks.points, tricks.shown = 0, nil
			notice(LABEL, "You are in service. We are looking for a car that needs you.")
		end,
		assigned = function(job)
			notice("Job " .. job.number .. ": " .. job.from.name, job.model.name .. ", $" .. job.pay)
			log(string.format("job %d %s, %s to %s, $%d", job.number, job.from.name, job.model.model, job.to.name, job.pay))
		end,
		paid = function(job, amount)
			save.earned, save.jobs = save.earned + amount, save.jobs + 1
			write_save()
			local how = job ~= nil and job.stars ~= nil and string.format(" %.1f stars, %d points.", job.stars, job.points) or ""
			notice(LABEL, "Paid $" .. amount .. "." .. how .. " Take your scooter from the back.")
			log("paid $" .. amount .. "." .. how)
		end,
		owed = function(_, amount) log("the bank did not take $" .. amount .. " yet") end,
		failed = function(job, why)
			-- A car you had and did not bring in is one star. One that was never there is not your fault.
			if job.car ~= nil and job.stars == nil then
				rate(1)
				tricks.points = 0
			end
			notice("Job lost", why)
			log("job lost: " .. why)
		end,
		job_end = function()
			write_save()
		end,
		service_end = function(why)
			objective(nil)
			World.helmet_off()
			World.leave(World.scooter, 25)
			notice(LABEL, "Off duty: " .. why)
			log("off duty: " .. why)
			played = nil
		end,
		error = function(where, why) log("error in " .. where .. ": " .. why) end,
	},
})

---------------------------------------------------------------- the app

local app = { open = false, since = 0, selected = 1, pieces = nil, next = 0 }

local function money(n) return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end

-- What is on the screen: only what you need at that moment.
local function page()
	local job, p = shift.job, { selected = app.selected }
	if not shift:in_service() then
		if save.rated > 0 then
			p.big, p.stars = string.format("%.1f", save.stars / save.rated), save.stars / save.rated
			p.message = save.jobs .. (save.jobs == 1 and " car" or " cars") .. " brought in"
			p.line = money(save.earned) .. " earned"
		else
			p.big, p.big_color, p.stars = "New", "off", 0
			p.message, p.line = "Bring in a car to get rated", "Jobs pay $50 to $1,200"
		end
		p.rows = { { "Go In Service", icon = "scooter", away = true, do_it = function() shift:start() end } }
		return p
	end
	-- First the one that does no harm: pressing A once too often must not end a job.
	p.rows = { { "New Scooter", World.player() == nil or World.riding(World.player()) ~= nil, icon = "scooter", away = true, do_it = function() World.bring_scooter() end } }
	if job == nil then
		p.bar, p.big, p.big_color = "In service", "Looking", "off"
		p.message = shift.none or "Finding you a car"
		p.line = shift.done > 0 and shift.done .. " brought in, " .. money(shift.earned) or "Stay close to your phone"
	elseif job.stars ~= nil then
		p.bar, p.big, p.big_color, p.stars = "Job " .. job.number, money(job.pay), "teal", job.stars
		p.message, p.line = "Your scooter is in the back", job.points .. " points"
	else
		local less, points = job.pay < job.full, Skill.points(tricks.points, job.hurt or 0)
		p.bar = "Job " .. job.number
		local place = shift:step().away and { icon = "flag", name = job.to.name, line = "Bring the car here" }
			or { icon = "pin", name = job.from.name, line = shift:step().short(job) }
		if job.hot and shift:step().away then place = { icon = "siren", name = "Lose the cops", line = "Then " .. job.to.name, color = "red" } end
		p.cards = { { icon = "car", name = job.model.name, line = job.kind.name }, place }
		p.big, p.side = money(job.pay), points .. " points"
		if less then
			p.big_color, p.alert = "red", true
			p.message = "Repair it for the full " .. money(job.full)
		end
	end
	if job ~= nil and job.stars == nil then table.insert(p.rows, { "Give Up This Job", do_it = function() shift:fail("Given up") end }) end
	table.insert(p.rows, { "Go Off Duty", do_it = function() shift:stop("see you, Fam") end })
	return p
end

-- What each button is to the game's menus and scripts. From VISE's menu kit (MIT).
local MENU = { UP = { 0x911CB09E, 0x0DC15ADD, 0x6319DB71 }, DOWN = { 0x4403F97F, 0xB1DA5574, 0x05CA7C52 },
	A = { 0x43DBF61F, 0x37933367, 0xC7B5340A }, B = { 0x308588E6, 0x22A3B800, 0x156F7119 } }
local PADS = { UP = "DPAD_UP", DOWN = "DPAD_DOWN", A = "A", B = "B" }
-- With VODKA's own keys, shift selects and R goes back on the phone.
local KEYS = { UP = { "UP" }, DOWN = { "DOWN" }, A = { "ENTER", "SHIFT" }, B = { "BACKSPACE", "R", "ESC", "RMB" } }
-- What the same buttons do on foot: phone, radar, holster, sprint, jump, crouch, hit, reload. Held back while the app is open.
-- The list is Patchbay's, by way of PROBER.
local HELD = { 0x4CF871D0, 0xBD38566B, 0x0F39B3D4, 0x972F8D1E, 0xE8342FF2, 0x580C4473, 0xF1301666, 0xD9D0E1C0, 0x8FFC75D6, 0xCEFD9220,
	0xDB096B85, 0xB2F377E8, 0x215BD5F2, 0x72C288E6, 0xE30CD707, 0x424BD2D2, 0x26A18F47, 0xD5D78128, 0xC70BFBB8, 0xADEAF48C, 0x4D437B2C, 0x98F5E04C,
	0xE7172434, 0x74DBAFDD, 0x3E99917E, 0xFEDBB790, 0x702C0B91 }

-- What else moves the phone's own screens: left, right, the two extra buttons (one opens its Reminders) and the two shoulders, each in
-- the three families the game has for them. From VISE's menu kit, as Patchbay uses it. Never for the phone while the app is open.
local PHONE = { 0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4, 0x65F9EC5B, 0x82A9B758, 0xDEB34313,
	0xFBD7B3E6, 0xA4DB0458, 0x6DB8C62F, 0xD596CFB0, 0x771D6E13, 0x7C0162C0, 0xCBD5B26E, 0xE624C062, 0xE885EF16,
	0x110AD1D2, 0x91E9231C, 0x17BEC168 }

-- How a button is heard at this moment without the game's help, or nil.
local function heard_directly(name)
	for _, key in ipairs(KEYS[name]) do if vise.input.is_down(key) == true then return "the keyboard" end end
	if type(vise.input.pad_is_down) == "function" and vise.input.pad_is_down(PADS[name]) == true then return "the controller" end
	return nil
end

local function heard_by(name)
	local how = heard_directly(name)
	if how ~= nil then return how end
	for _, action in ipairs(MENU[name]) do
		if yes("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, action) then return "the game" end
	end
	return nil
end

-- was: which buttons are down. seen: when each was last heard. quiet: since when none was. sure: those heard without the game's help.
-- game: one was heard with it.
local buttons = { was = {}, seen = {}, quiet = 0, sure = {}, game = false, told = {} }
local LET_GO = 0.08 -- seconds; the game can tick twice in a frame, and the second time a held-back button is not heard

-- What is down now counts as already pressed.
local function settle()
	for name in pairs(KEYS) do buttons.was[name], buttons.seen[name] = true, clock end
	buttons.quiet = clock
end

-- Whether the phone may have this button too. The game says "not pressed" of what is held back, so a button that only the game hears
-- must not be: then the app would never hear it, and you could not get out. Select and back are therefore held back only once they
-- were heard from the controller or keyboard itself. Select on the phone opens this app again, and back puts the phone away: no harm.
-- Up and down would move the phone's choice under the app, so those only when there is no other way.
local function shared(name)
	local quiet = clock - buttons.quiet
	if name == "A" or name == "B" then return not buttons.sure[name] or quiet > 20 end
	return not buttons.sure[name] and (app.rows or 0) > 1 and (buttons.game or quiet > 6)
end

local function hold_back()
	for _, action in ipairs(HELD) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
	for _, action in ipairs(PHONE) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
	for name, actions in pairs(MENU) do
		if not shared(name) then
			for _, action in ipairs(actions) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
		end
	end
end

-- Reads the buttons and then keeps them from the game, in this order. Returns what was newly pressed, and whether anything is down.
local function read_buttons()
	local new, any = {}, false
	for name in pairs(KEYS) do
		local how = heard_by(name)
		if how ~= nil then
			buttons.seen[name] = clock
			if how == "the game" then buttons.game = true else buttons.sure[name] = true end
			if not buttons.told[name .. how] then
				buttons.told[name .. how] = true
				log(name .. " heard from " .. how)
			end
		end
		local down = how ~= nil or buttons.was[name] and clock - buttons.seen[name] < LET_GO
		new[name] = down and not buttons.was[name]
		if new[name] then buttons.quiet = clock end
		buttons.was[name] = down
		any = any or down
	end
	hold_back()
	return new, any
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
		if a > 0 and b > 0 then
			Draw.set_screen(a, b)
			return a, b
		end
	end
	return 1920, 1080
end

local tile = { wait = 2, key = nil, id = nil, why = "" }

-- Tells VISE that something is shown over the phone's home screen, so that it and other apps keep off it. The home screen forgets
-- that whenever it builds itself anew, so it is said again, unless another app has it.
local function claim(on)
	local phone = vise.gameui.phone
	if tile.id == nil or type(phone.overlay_set) ~= "function" then return end
	if not on then
		if app.claimed then pcall(phone.overlay_set, tile.id, false) end
		app.claimed = false
		return
	end
	if app.claimed and type(phone.screen_state) == "function" then
		local ok, state = pcall(phone.screen_state)
		if not ok or type(state) ~= "table" or not state.home_active or state.native_overlay_busy then return end
	end
	app.claimed = pcall(phone.overlay_set, tile.id, true, LABEL)
end

local function close()
	claim(false)
	app.open, app.pieces = false, nil
	app.rest = clock + 0.3 -- the button that closed it must do nothing on the phone or in the game
end

local function open()
	app.open, app.since, app.selected, app.away, app.next, app.rest = true, clock, 1, nil, 0, nil
	settle()
	Screen.art = Draw.picture("scooterfam/art.png", "scooterfam_art")
	claim(true)
end

-- Puts the phone away, so that you can get on the scooter: back, held for a moment as a finger does. (The game's own calls to take
-- the phone away did not work in PROBER's tests.) First the button that was pressed must be let go, or the phone would hear it.
local function put_away()
	local past = clock - app.leaving
	if not phone_open() then
		if app.pushed then log("the phone is put away") end
		app.leaving, app.pushed = nil, nil
	elseif past > 4 then
		log("the phone did not go away")
		app.leaving, app.pushed = nil, nil
	elseif past < 0.25 then
		local _, any = read_buttons()
		if any then app.leaving = math.max(app.leaving, clock - 0.15) end
	elseif past < 0.4 or past >= 1.6 and past < 1.75 then
		app.pushed = true
		for _, action in ipairs(MENU.B) do call("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, action, 1.0) end
	end
end

local function run_app()
	if app.leaving ~= nil then return put_away() end
	if not app.open then
		if app.rest ~= nil then
			local _, any = read_buttons()
			if clock > app.rest and (not any or clock > app.rest + 3) then app.rest = nil end
		elseif phone_open() then -- the press that opens the app tells how select is heard
			for name in pairs(PADS) do if not buttons.sure[name] and heard_directly(name) ~= nil then buttons.sure[name] = true end end
		end
		return
	end
	-- The phone was put away: so is the app.
	if phone_open() then app.away = nil else app.away = app.away or clock end
	if app.away ~= nil and clock - app.away > 0.3 then return close() end
	claim(true)
	local new = read_buttons()
	local up, down, go, back = new.UP, new.DOWN, new.A, new.B
	if back then return close() end
	if clock - app.since < 0.9 then return end
	if app.splash then app.splash, app.next = false, 0 end
	local p = page()
	app.rows = #p.rows
	if up then app.selected = app.selected - 1 elseif down then app.selected = app.selected + 1 end
	app.selected = (app.selected - 1) % #p.rows + 1
	if go and not p.rows[app.selected][2] then
		local row = p.rows[app.selected]
		row.do_it()
		app.selected = 1
		if row.away then
			close()
			app.rest, app.leaving = nil, clock
			return
		end
	end
	if up or down or go then app.next = 0 end
end

-- The page is laid out four times a second, and at once after a press. The pieces go on the phone every frame.
local function draw_app(w, h)
	local ent = Glass.phone()
	local square = ent == nil or not Glass.works()
	if square ~= Screen.square then Screen.square, app.next = square, 0 end
	if app.pieces == nil or clock >= app.next then
		app.next = clock + 0.25
		local splash = clock - app.since < 0.9
		if splash then app.splash = true end
		local out, why = Glass.record(Draw, function()
			if splash then return Screen.splash(Draw) end
			Screen.page(Draw, page())
		end)
		if out ~= nil then
			app.pieces = out
		elseif not app.broken then
			app.broken = true
			log("the page could not be drawn: " .. why)
		end
	end
	if app.pieces == nil then return end
	if ent ~= nil and Glass.works() then
		if Glass.take(ent) then Glass.draw(ent, app.pieces) end -- else the last surface is still being given back
		if Glass.works() then return end
	end
	Glass.over(ent, app.pieces, w, h)
end

local function draw(dt)
	local t = tricks.shown
	if t ~= nil and clock - t.at > 1.8 then t, tricks.shown = nil, nil end
	if not app.open and t == nil then return end
	local w, h = size()
	Draw.begin_frame(dt)
	if Draw.state.skipped then return Glass.hold() end -- a second tick in the same frame of the game
	if app.open and Draw.backend() == "game" then
		draw_app(w, h)
	elseif t ~= nil and not app.open then
		Screen.trick(Draw, t, math.min(1, (1.8 - (clock - t.at)) / 0.4))
	end
	Draw.end_frame()
end

local function run_tile(dt)
	local phone = type(vise.gameui) == "table" and vise.gameui.phone or nil
	if type(phone) ~= "table" then return end
	if tile.id ~= nil then
		local ok, pressed, why = pcall(phone.app_poll, tile.id)
		-- While the app is up or just closed, it is a select that the phone heard as well.
		if ok and pressed == tile.id and not app.open and app.rest == nil and app.leaving == nil then open() end
		if ok and why == "not_found" then tile.id = nil end
		return
	end
	tile.wait = tile.wait - dt
	if tile.wait > 0 then return end
	tile.wait = phone_open() and 1 or 5
	if tile.key == nil then
		local ok, key, why = pcall(vise.gameui.picture_load, "scooterfam/tile.png", "scooterfam_tile")
		if not ok or type(key) ~= "string" then
			if tile.why ~= "icon" then log("no icon: " .. tostring(why or key)) end
			tile.why = "icon"
			return
		end
		tile.key = key
	end
	local ok, id, why = pcall(phone.app_add, "scooter_fam", LABEL, tile.key)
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

-- What was being done for the first time when the game went down is not done again.
for key, off in pairs({ try_glass = "no_glass", try_paint = "no_paint", try_worker = "no_worker" }) do
	if save[key] == 1 then
		save[key], save[off] = 0, 1
		log("the game went down during " .. key .. ", so that stays off from now on")
		write_save()
	end
end
Glass.on, World.paint, World.workers = save.no_glass == 0, save.no_paint == 0, save.no_worker == 0

local function run_skill(dt)
	local me = shift:in_service() and World.player() or nil
	if me ~= nil then skill:tick(dt, World.ride(me)) end
end

vise.on_tick(function(dt)
	clock = clock + dt
	run_tile(dt)
	run_skill(dt)
	shift:tick(dt)
	World.tick()
	objective(shift:text())
	blips:tick()
	run_app()
	draw(dt)
	Glass.tend()
end)

vise.on_unload(function(reason)
	-- A proper end of the session: what was being tried did no harm.
	if save.try_glass + save.try_paint + save.try_worker > 0 then
		save.try_glass, save.try_paint, save.try_worker = 0, 0, 0
		write_save()
	end
	if reason == "shutdown" then return end
	shift:stop("the mod was reloaded")
	World.clear()
	blips:cleanup()
	claim(false)
	Glass.leave()
	if tile.id ~= nil then pcall(vise.gameui.phone.app_remove, tile.id) end
end)

log("0.1.0 ready: " .. #Places.pickups .. " job places, " .. #Places.dropoffs .. " drop-offs, " .. #Cars .. " cars")
