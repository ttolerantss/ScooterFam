-- Plays jobs in the pretend game. SCENE picks one: each runs in a world of its own.
local Cat = require("cat_and_mouse")
local Places = require("scooterbros_places")
local done = 0
local function check(name, yes) if not yes then error("FAILED: " .. name .. "\n" .. table.concat(G.logs, "\n"), 0) end done = done + 1 end
local function on_duty() open_app() choose(1) run(3) end
local function blip() return assert(G.blips[1], "no blip") end
local function go(x, y, z) if G.ride then local c = G.cars[G.ride] c.x, c.y, c.z = x, y, z or 3 else G.at = { x, y, z or 3 } end end
-- To the place, and into the car. Returns the car and what the place is.
local function fetch()
	for _ = 1, 400 do if G.goal and G.goal:find("Go to job place", 1, true) then break end run(0.1) end
	local number = tonumber(assert(G.goal, "no job"):match("place (%d+)"))
	local place = Places.pickups[number]
	assert(place.number == number)
	local b = blip()
	go(b[1] + 100, b[2], b[3]) run(4)
	local id, c = find("car")
	assert(id and c.open, "no car at " .. place.name)
	go(b[1] + 20, b[2], b[3]) run(0.3)
	assert(G.goal:find("Get in the", 1, true), G.goal)
	local rode = G.ride
	G.ride = id run(0.3)
	if rode then local s = G.cars[rode] s.x, s.y = b[1] + 3, b[2] end
	return id, c, place
end
local function deliver(id, c)
	local b = blip()
	go(c.x + 40, c.y) run(0.2)
	G.stars = 0
	c.speed = 15 go(b[1], b[2], b[3]) run(0.5)
	assert(G.goal:find("Bring the", 1, true), "it must stand still first: " .. tostring(G.goal))
	c.speed = 0 run(0.3)
end
local function take(id, c)
	run(2)
	G.ride, G.at = nil, { c.x - math.sin(c.h) * 2, c.y + math.cos(c.h) * 2, c.z } run(0.3)
	assert(G.goal and G.goal:find("scooter from the back", 1, true), "goal " .. tostring(G.goal))
	-- behind the car, whichever way it stands
	G.at = { c.x + math.sin(c.h) * 3, c.y - math.cos(c.h) * 3, c.z } run(0.3)
end

local S = {}
function S.whole()
	run(5)
	check("asks nothing before it is opened", G.goal == nil and #G.panel == 0 and G.look == "own")
	open_app()
	check("the app opens after the phone is gone", #G.panel > 50 and G.tile == 3)
	tap("A") run(4)
	check("the app goes away when you go in service", #G.panel == 0)
	check("helmet on", G.look == "own+helmet")
	local s = find("scooter")
	check("a scooter beside you", s ~= nil and count_cars("scooter") == 1)
	G.ride = s
	local id, c, place = fetch()
	check("the old scooter is still there while you are near", G.cars[s] ~= nil)
	deliver(id, c)
	check("paid in the band", G.bank > 1000 and G.bank <= 2200 and said("Paid $") ~= nil)
	check("the lid is open", c.doors[5] or c.doors[2] and c.doors[3])
	check("the first scooter was picked up", G.cars[s] == nil)
	take(id, c)
	check("the scooter is out and solid", count_cars("scooter") == 1)
	local s2, c2 = find("scooter")
	check("and stands behind the car", c2.on == nil and c2.solid and s2 ~= s)
	run(1)
	check("the job is over", G.goal == nil and #G.blips == 0 and G.stored.jobs == 1 and G.stored.earned == G.bank - 1000)
	G.ride = s2
	-- and again, ten times
	for n = 2, 11 do
		local before = G.bank
		id, c, place = fetch()
		if place.kind == "gang" then check("gang cars are loud", c.loud == true) end
		deliver(id, c) take(id, c) run(0.5)
		local pay = G.bank - before
		local band = ({ easy = { 50, 250 }, odd = { 150, 500 }, gang = { 400, 900 }, impound = { 600, 1200 } })[place.kind]
		check("job " .. n .. " pays for its kind", pay >= band[1] and pay <= band[2])
		G.ride = find("scooter")
		check("no cars pile up", count_cars() <= 4)
	end
	check("eleven jobs", G.stored.jobs == 11)
	G.ride = nil
	open_app() local rows = G.panel
	tap("DPAD_UP") tap("A") run(0.5)
	check("off duty from the last row", G.look == "own" and G.goal == nil and said("Off duty") ~= nil)
	tap("B") G.at = { 5000, 5000, 3 } run(3)
	for id, c in pairs(G.cars) do table.insert(G.logs, string.format("LEFT %s %s at %.0f %.0f, on %s, made %.1f of %.1f, count %d %d", id, c.key, c.x, c.y, tostring(c.on), c.born, G.t, require("scooterbros_world").count())) end
	check("nothing is left in the world", count_cars() == 0 and outfits_left() == 0)
	check("few enough pieces", G.most <= 340)
end
function S.impound()
	on_duty()
	-- walk next to an impound lot, so that one is among the nearest
	local got = false
	for _ = 1, 400 do
		if G.goal and Places.pickups[tonumber(G.goal:match("place (%d+)") or 0)] and Places.pickups[tonumber(G.goal:match("place (%d+)"))].kind == "impound" then got = true break end
		if G.goal then open_app() choose(1) tap("B") end
		run(1)
	end
	check("an impound job comes along", got)
	local id, c = fetch()
	check("no stars yet", G.stars == 0)
	local b = blip()
	go(c.x + 40, c.y) run(0.3)
	check("a star for taking it", G.stars == 1 and G.goal == "Lose the cops")
	go(b[1], b[2], b[3]) run(1)
	check("no delivery with the police behind you", G.bank == 1000)
	G.stars = 0 run(0.3)
	check("then it is taken", G.bank >= 1600)
end
function S.dents()
	on_duty() local id, c, place = fetch() c.health = 0 deliver(id, c)
	local pay = G.bank - 1000
	check("a wreck that still drives pays half, at least 50", pay >= 50 and pay <= 600)
end
function S.wrecked()
	on_duty() local id, c = fetch() c.dead = true run(0.3)
	check("a wrecked car loses the job", said("The car was wrecked") and G.bank == 1000 and G.look == "own+helmet")
	run(12) check("and another comes", G.goal and G.goal:find("Go to job place", 1, true))
end
function S.gone()
	on_duty() local id, c = fetch() G.ride = nil G.cars[id] = nil run(0.3)
	check("a car that is gone loses the job", said("The car is gone") ~= nil)
end
function S.left()
	on_duty() local id, c = fetch() G.ride = nil go(c.x + 300, c.y) run(0.5)
	check("leaving it far behind loses the job", said("You left the car behind") ~= nil)
	run(2) check("and it is cleared away", G.cars[id] == nil)
end
local function ends(what, why)
	on_duty() fetch() what() run(0.5)
	check(why .. " ends the shift", said("Off duty: " .. why) ~= nil and G.goal == nil and #G.blips == 0 and G.bank == 1000)
end
function S.died() ends(function() G.dead = true end, "You died") check("your clothes are back", G.look == "own" and outfits_left() == 0) end
function S.arrested() ends(function() G.arrest = true end, "You were arrested") check("your clothes are back", G.look == "own") end
function S.mission() ends(function() G.scene = true end, "The story goes first") end
function S.loaded() ends(function() G.loading, G.cars, G.ride = true, {}, nil end, "The game was loaded") end
function S.switched() ends(function() G.me = "M2" G.look = "hers" G.ride = nil end, "Somebody else is played now") check("the other one keeps their clothes", G.look == "hers" and outfits_left() == 0) end
function S.unloaded()
	on_duty() local id, c = fetch() stop("reload")
	check("all is undone at once", G.look == "own" and G.goal == nil and #G.blips == 0 and G.tile == nil and outfits_left() == 0)
	check("only the car you sit in stays", count_cars() == 1 and G.cars[id] ~= nil)
end
function S.unload_waiting() on_duty() stop("reload") check("nothing stays", count_cars() == 0 and G.look == "own") end
function S.shutdown() on_duty() local n = G.calls["ENTITY::DELETE_ENTITY"] stop("shutdown") check("no calls when the game closes", G.calls["ENTITY::DELETE_ENTITY"] == n) end
function S.no_helmet()
	G.no_clothes = true on_duty() run(10)
	check("no helmet, but work goes on", G.look == "own" and logged("it did not load") and outfits_left() == 0 and G.goal ~= nil)
end
function S.no_outfit() G.no_outfit = true on_duty() run(8) check("work without clothes calls", G.look == "own" and G.goal ~= nil) end
function S.woman() G.male = false on_duty() check("her helmet", G.look == "own+helmet") end
function S.lap() -- quick off and on again, before the clothes have loaded
	open_app() choose(1) run(0.2) open_app() tap("DPAD_UP") tap("A") run(3)
	check("never half dressed", G.look == "own" and outfits_left() == 0)
end
function S.no_cars()
	G.refuse = true on_duty()
	for _ = 1, 100 do if G.goal then break end run(0.1) end
	local b = blip() go(b[1] + 50, b[2]) run(3)
	check("no car can be made: the job ends, the shift does not", said("The car was already gone") ~= nil and G.look == "own+helmet")
end
function S.busy_bay()
	on_duty() for _ = 1, 100 do if G.goal then break end run(0.1) end
	local place = Places.pickups[tonumber(G.goal:match("place (%d+)"))]
	if #place.bays < 2 then return end
	local b = place.bays[1] new_car("0XOTHER", b[1], b[2], b[3])
	go(b[1] + 80, b[2], b[3]) run(4)
	local _, c = find("car")
	check("the next bay when the first is taken", c and math.abs(c.x - place.bays[2][1]) < 0.1)
end
function S.no_scooter_model()
	G.unknown = "EBOOST" on_duty() local id, c = fetch() deliver(id, c) check("paid", G.bank > 1000)
	G.ride, G.at = nil, { c.x + 5, c.y, c.z } run(2) check("no scooter to take: it goes on", G.stored and G.stored.jobs == 1)
end
function S.walk_off()
	on_duty() local id, c = fetch() deliver(id, c) G.ride = nil go(c.x + 100, c.y) run(1)
	check("you may leave the scooter", G.stored.jobs == 1)
	run(3) check("it does not stay in the world", count_cars() == 0)
end
function S.bank_full() on_duty() local id, c = fetch() G.bank_full = true deliver(id, c) check("not paid yet", G.bank == 1000) G.bank_full = nil run(7) check("paid later", G.bank > 1000) local n = G.bank run(20) check("once", G.bank == n) end
function S.bank_broken() on_duty() local id, c = fetch() G.bank_broken = true deliver(id, c) G.bank_broken = nil run(20) check("a broken bank call is not repeated", G.bank == 1000 and G.calls["VISE::_BANK_CREDIT"] == 1) end
function S.other_ways() G.other_way, G.dim = true, 4 on_duty() local id, c = fetch() deliver(id, c) take(id, c) run(0.5) check("lists and sizes the other way round", G.stored and G.stored.jobs >= 1) end
function S.buttons()
	open_app() check("open", #G.panel > 0) tap("B") check("B closes it", #G.panel == 0)
	check("the button does not reach the game", G.t - G.held < 0.3) run(1) local at = G.held run(1) check("then the buttons are free", G.held == at)
	open_app() G.phone = true run(0.2) check("the phone goes first", #G.panel == 0) G.phone = false
	G.phone = true run(1.2) G.pressed = true run(0.1) G.pad.A = true G.phone = false run(2.5) check("A held from the tile chooses nothing", G.goal == nil and G.look == "own") G.pad.A = nil run(0.1) tap("A") run(3) check("pressed anew it does", G.look == "own+helmet")
	-- the game's own way to hear a controller
	open_app() G.control = { [0x22A3B800] = true } run(0.2) G.control = nil check("B through the game's buttons", #G.panel == 0)
end
function S.stuck_phone() G.stuck = true G.phone = true run(1.5) G.pressed = true run(5) check("says to put the phone away", said("Put your phone away") ~= nil) run(15) check("and gives up", #G.panel == 0) end
function S.pages() -- every place and car fits on the page
	local Screen, Draw, Cars = require("scooterbros_screen"), require("ui_kit_draw"), require("scooterbros_cars")
	Draw.begin_frame()
	local names = { Places.pickups, Places.dropoffs, Cars }
	for i = 1, 66 do -- too long a word is an error in the pretend drawing library
		local l = {}
		for n, list in ipairs(names) do l[n] = { "At", (list[i] or list[1]).name } end
		Screen.page(Draw, 1400, 200, { title = "Job " .. i, lines = l, note = "Go to job place " .. i, rows = { { "Give Up This Job" } }, selected = 1, foot = "A Select    B Close" })
	end
	check("places", #Places.pickups == 66 and #Places.dropoffs == 21)
	local seen = {}
	for _, l in pairs({ Places.pickups, Places.dropoffs }) do for i, p in ipairs(l) do
		assert(p.number == i and #p.bays >= 1 and p.name ~= "", p.name)
		for _, b in ipairs(p.bays) do assert(#b == 4 and math.abs(b[4]) <= 3.15 and math.abs(b[1]) < 9000 and math.abs(b[2]) < 9000) end end end
	for _, c in ipairs(Cars) do assert(not seen[c.model], c.model) seen[c.model] = true end
	check("cars of every grade", #Cars > 40)
end
assert(S[SCENE], SCENE)()
return done
