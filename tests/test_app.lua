-- Plays jobs in the pretend game. SCENE picks one: each runs in a world of its own.
local Cat = require("cat_and_mouse")
local Places = require("scooterfam_places")
local done = 0
local function check(name, yes) if not yes then error("FAILED: " .. name .. "\n" .. table.concat(G.logs, "\n"), 0) end done = done + 1 end
local function on_duty() open_app() choose(1) close_app() run(2) end
local function blip() return assert(G.blips[1], "no blip") end
local function go(x, y, z) if G.ride then local c = G.cars[G.ride] c.x, c.y, c.z = x, y, z or 3 else G.at = { x, y, z or 3 } end end
-- The place the line on the screen tells of, or nil.
local function told()
	local name = G.goal and G.goal:match("^Go to (.+)$")
	for _, p in ipairs(Places.pickups) do if name == (p.say or p.name) then return p end end
end
-- To the place, and into the car. Returns the car and what the place is.
local function fetch()
	for _ = 1, 400 do if G.goal and G.goal:find("Go to ", 1, true) then break end run(0.1) end
	local place = assert(told(), "no job, or an unknown place: " .. tostring(G.goal))
	local b = blip()
	go(b[1] + 100, b[2], b[3]) run(4)
	local id, c = find("car")
	assert(id and c.open, "no car at " .. place.name)
	go(b[1] + 20, b[2], b[3]) run(0.3)
	assert(G.goal:find("Get in ", 1, true), G.goal)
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
	assert(G.goal:find("Bring ", 1, true), "it must stand still first: " .. tostring(G.goal))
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
	check("the app is on the phone's own screen, and nowhere else", #G.glass > 50 and #G.panel == 0 and G.shown == 101 and G.phone and G.claimed)
	check("the tries are written down", G.stored.try_glass == 1)
	tap("A") run(4)
	check("the phone goes away when you go in service", not G.phone and #G.glass + #G.panel == 0 and G.shown == nil and not G.claimed)
	run(6) check("and all went well", G.stored.try_glass == 0 and G.stored.try_paint == 0 and G.stored.no_glass == 0)
	close_app()
	check("the phone has its own screen back", #G.glass == 0 and G.shown == nil and not G.claimed and G.surfaces[1] == false)
	check("without workers it is the plain helmet", G.style == "44E21C90")
	check("helmet on", G.look == "own+helmet")
	local s = find("scooter")
	check("a scooter beside you", s ~= nil and count_cars("scooter") == 1)
	local m = G.cars[s].mods
	check("in teal and black, without stickers", m[1] == 0xC8F9DE8D and m[2] == 0xF4C66348 and m[3] == 0xDF241E6F and m[4] == 0x715FD87B and m[5] == nil)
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
		check("no car is loud", c.loud == nil and c.alarm == nil)
		deliver(id, c) take(id, c) run(0.5)
		local pay = G.bank - before
		local band = ({ easy = { 50, 250 }, odd = { 150, 500 }, gang = { 400, 900 }, impound = { 600, 1200 } })[place.kind]
		check("job " .. n .. " pays for its kind", pay >= band[1] and pay <= band[2])
		G.ride = find("scooter")
		check("no cars pile up", count_cars() <= 4)
	end
	check("eleven jobs", G.stored.jobs == 11)
	G.ride = nil
	check("eleven whole cars are 4 stars", G.stored.rated == 11 and math.abs(G.stored.stars - 44) < 0.01)
	open_app()
	tap("DPAD_UP") tap("A") run(0.5)
	check("off duty from the last row", G.look == "own" and G.goal == nil and said("Off duty") ~= nil)
	close_app() G.at = { 5000, 5000, 3 } run(3)
	for id, c in pairs(G.cars) do table.insert(G.logs, string.format("LEFT %s %s at %.0f %.0f, on %s, made %.1f of %.1f, count %d %d", id, c.key, c.x, c.y, tostring(c.on), c.born, G.t, require("scooterfam_world").count())) end
	check("nothing is left in the world", count_cars() == 0 and outfits_left() == 0)
	check("few enough pieces", G.most <= 340)
end
function S.impound()
	on_duty()
	-- walk next to an impound lot, so that one is among the nearest
	local got = false
	for _ = 1, 400 do
		if told() and told().kind == "impound" then got = true break end
		if G.goal then open_app() choose(2) close_app() end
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
	check("and is one star", G.stored.stars == 1 and G.stored.rated == 1)
end
local function full_pay() return tonumber(logged("scooterfam: job "):match("%$(%d+)")) end
function S.scratch()
	on_duty() local id, c = fetch() c.health = 920 deliver(id, c)
	check("a scratch costs nothing", G.bank - 1000 == full_pay() and G.stored.stars == 4 and not said("The car is damaged"))
end
function S.damaged()
	on_duty() local id, c = fetch() c.health = 450 run(0.2)
	check("you are told", said("The car is damaged") ~= nil)
	deliver(id, c)
	local pay = G.bank - 1000
	check("damage costs pay and stars", pay < full_pay() or pay == 50) check("stars", G.stored.stars < 3)
end
function S.engine()
	on_duty() local id, c = fetch() c.engine = 300 run(0.2) check("a broken engine counts too", said("The car is damaged") ~= nil)
end
function S.repaired()
	on_duty() local id, c = fetch() c.health, c.engine = 300, 500 run(1) c.health, c.engine = 1000, 1000 run(0.2)
	check("a repair is noticed", said("Good as new") ~= nil)
	deliver(id, c) check("and wins all of it back", G.bank - 1000 == full_pay() and G.stored.stars == 4)
end
-- On the scooter, at speed. Returns it.
local function rolling() on_duty() local id, c = find("scooter") G.ride = id c.speed = 7 run(0.5) return id, c end
local function fly(c, seconds, turn) c.air = true for _ = 1, math.floor(seconds * 20 + 0.5) do c.h = c.h + (turn or 0) / (seconds * 20) run(0.05) end c.air = false run(0.6) end
function S.tricks()
	local id, c = rolling()
	fly(c, 0.4) check("a hop is shown", #G.panel > 3)
	run(7) check("and gone again", #G.panel == 0)
	fly(c, 0.8) fly(c, 1.3, math.pi * 2.02) run(5) -- 60, then 120 + 200, times 1.25
	G.ride = nil run(0.2) G.at = { c.x, c.y, c.z }
	local i, k = fetch() deliver(i, k)
	check("25 and 475 points make it more than five stars, so five", G.stored.best == 475 and G.stored.stars == 5)
end
function S.bails()
	local id, c = rolling()
	fly(c, 0.8) c.air = true run(0.5) G.fell, G.ride = true, nil run(0.3) G.fell = nil c.air, c.speed = false, 0 run(5)
	G.at = { c.x, c.y, c.z }
	local i, k = fetch() deliver(i, k)
	check("a fall loses the run", G.stored.best == 0 and G.stored.stars == 4)
end
function S.no_jump()
	local id, c = rolling() c.speed = 0 fly(c, 1) run(5)
	G.ride = nil G.at = { c.x, c.y, c.z } local i, k = fetch() deliver(i, k)
	check("hanging about in the air without speed is no trick", G.stored.best == 0)
end
function S.close_one()
	local id, c = rolling()
	local _, t = new_car("0XTRAFFIC", c.x + 2, c.y, c.z) t.speed = 12 run(0.4) t.x = t.x + 50 run(5)
	local _, p = new_car("0XPARKED", c.x - 2, c.y, c.z) run(5) p.x = p.x - 50
	G.ride = nil G.at = { c.x, c.y, c.z } local i, k = fetch() deliver(i, k)
	check("past moving traffic counts, once, and a parked car does not", G.stored.best == 40)
end
function S.failed_rating()
	on_duty() local id, c = fetch() c.dead = true run(0.3) check("a wreck is one star", G.stored.rated == 1 and G.stored.stars == 1)
end
function S.in_car() -- no phone in the hand
	on_duty() fetch() open_app() check("over the picture then", #G.glass == 0 and #G.panel > 50)
	close_app() check("and gone after", #G.panel == 0)
end
function S.no_screen() G.no_target = true open_app() run(8) check("a phone without a screen of its own: over the picture", #G.panel > 50 and #G.glass == 0) end
function S.style_missing() G.no_style = "44E21C90" on_duty() check("the other plain helmet when one is not there", G.look == "own+helmet" and G.style == "82350D8C") end
function S.style_slow() G.slow_style = "44E21C90" on_duty() run(12) check("or does not load", G.look == "own+helmet" and G.style == "82350D8C") end
function S.worker()
	G.workers = true on_duty()
	check("the worker's own helmet", G.look == "own+helmet" and G.style == "AABBCCDD" and logged("the worker's helmet is on"))
	check("they are gone again, and were never seen", G.worker == nil and G.hired == 1)
	check("it is written down that it went well", G.stored.try_worker == 0 and G.stored.no_worker == 0)
	check("what they wear is in the log", logged("a worker wears 44E21C9011111111 AABBCCDDD18B497C"))
	open_app() tap("DPAD_UP") tap("A") run(1) check("off duty", G.look == "own" and outfits_left() == 0)
	tap("A") run(4) check("and on again", G.look == "own+helmet" and G.hired == 2 and G.worker == nil)
end
function S.worker_hat() -- a helmet we have no number for is known by its kind
	G.workers, G.hat = true, "0x1234567855555555" G.worker_wears = { "0x44e21c9011111111", G.hat } on_duty()
	check("found by its kind", G.style == "hat" and G.look == "own+helmet" and G.worker == nil)
end
function S.worker_trouble()
	local function plain(what) check(what, G.look == "own+helmet" and G.style == "44E21C90" and G.worker == nil and G.stored.try_worker == 0) open_app() tap("DPAD_UP") tap("A") run(1) close_app() check("own clothes", G.look == "own" and outfits_left() == 0) G.style = nil end
	G.workers = true
	G.refuse_worker = true on_duty() plain("refused") G.refuse_worker = nil
	G.worker_wears = { "0x44e21c9011111111" } on_duty() run(5) plain("bareheaded") G.worker_wears = nil
	G.slow_worker = 8 on_duty() run(10) plain("too late, and sent away all the same") G.slow_worker = nil
	G.slow_worker = 5 on_duty() open_app() tap("DPAD_UP") tap("A") run(10) check("off duty before they came", G.look == "own" and G.worker == nil and outfits_left() == 0)
end
function S.wrecked()
	on_duty() local id, c = fetch() c.dead = true run(0.3)
	check("a wrecked car loses the job", said("The car was wrecked") and G.bank == 1000 and G.look == "own+helmet")
	run(12) check("and another comes", G.goal and G.goal:find("Go to ", 1, true))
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
	G.no_clothes = true on_duty() run(20)
	check("no helmet, but work goes on", G.look == "own" and logged("style 2 did not load") and outfits_left() == 0 and G.goal ~= nil)
end
function S.no_outfit() G.no_outfit = true on_duty() run(8) check("work without clothes calls", G.look == "own" and G.goal ~= nil) end
function S.woman() G.male = false on_duty() check("her helmet", G.look == "own+helmet") end
function S.lap() -- quick off and on again, before the clothes have loaded
	open_app() choose(1) run(0.2) G.dead = true run(3)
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
	local place = assert(told())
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
function S.bank_full()
	on_duty() local id, c = fetch() G.bank_full = true deliver(id, c)
	check("cash when the bank is full", G.bank == 1000 and G.cash - 200 == full_pay() and said("in cash") ~= nil)
	run(20) check("once", G.cash - 200 == full_pay() and G.stored.earned == full_pay())
end
function S.bank_nearly_full() on_duty() local id, c = fetch() G.bank_full = 40 deliver(id, c) check("all of it in cash", G.bank == 1000 and G.cash - 200 == full_pay()) end
function S.bank_away() on_duty() local id, c = fetch() G.bank_full = -1 deliver(id, c) check("cash when the bank cannot run", G.bank == 1000 and G.cash - 200 == full_pay()) end
function S.nowhere()
	on_duty() local id, c = fetch() G.bank_full, G.no_wallet = true, true deliver(id, c)
	check("not paid yet", G.bank == 1000 and G.cash == 200 and G.stored.earned == 0)
	G.no_wallet = nil run(7) check("paid later", G.cash - 200 == full_pay())
	run(20) check("once", G.cash - 200 == full_pay())
end
function S.wallet_full()
	on_duty() local id, c = fetch() G.bank_full, G.cash = true, 999999990 deliver(id, c)
	check("nothing is lost over the top", G.cash == 999999990 and G.stored.earned == 0)
	G.bank_full = nil run(7) check("then the bank", G.bank - 1000 == full_pay())
end
function S.bank_broken() on_duty() local id, c = fetch() G.bank_broken = true deliver(id, c) G.bank_broken = nil run(20) check("a broken bank call is not repeated", G.bank == 1000 and G.calls["VISE::_BANK_CREDIT"] == 1) end
function S.other_ways() G.other_way, G.dim = true, 4 on_duty() local id, c = fetch() deliver(id, c) take(id, c) run(0.5) check("lists and sizes the other way round", G.stored and G.stored.jobs >= 1) end
function S.buttons()
	open_app() check("open", #G.glass > 0) tap("B") check("B closes it, and the phone stays", #G.glass == 0 and G.phone)
	check("the button does not reach the phone", G.t - G.held < 0.3) run(1) local at = G.held run(1) check("then the buttons are free", G.held == at)
	G.phone = false run(1) open_app() G.phone = false run(0.5) check("away with the phone, away with the app", #G.glass + #G.panel == 0 and not G.claimed)
	G.phone = true run(1.2) G.pad.A = true G.pressed = true run(2.5) check("A held from the tile chooses nothing", G.goal == nil and G.look == "own") G.pad.A = nil run(0.1) tap("A") run(3) check("pressed anew it does", G.look == "own+helmet") open_app()
	G.claimed = false run(0.2) check("the home screen is claimed again when it was rebuilt", G.claimed == true)
	-- the game's own way to hear a controller
	G.control = { [0x22A3B800] = true } run(0.2) G.control = nil check("B through the game's buttons", #G.glass == 0)
end
local A, B, DOWN = 0x43DBF61F, 0x22A3B800, 0x4403F97F
function S.game_buttons() -- only the game hears the buttons, and the app holds them back
	open_app() game_tap(A) run(1) check("select starts the shift", G.look == "own+helmet")
	run(8) open_app() game_tap(DOWN) game_tap(A) run(0.5) check("down, then select", said("Given up") ~= nil)
	game_tap(B) run(0.5) check("back closes it", #G.glass == 0 and G.phone)
end
function S.twice() -- two ticks in one frame: the second one hears nothing, which must not count as letting go
	G.twice = true
	on_duty() run(8) local goal = G.goal open_app()
	G.control = { [A] = true } run(1.5) G.control = nil run(0.2)
	check("one long press is one press", G.goal == goal and G.look == "own+helmet")
	game_tap(B) run(0.5) check("back closes it", #G.glass == 0)
end
function S.phone_away()
	open_app() G.pad.A = true run(1.5) check("not while the button is still held", G.phone and G.backs == nil and #G.glass == 0)
	G.pad.A = nil run(1) check("then the phone goes away", not G.phone and logged("the phone is put away"))
	local backs = G.backs run(3) check("and back is let go", G.backs == backs) local at = G.held run(1) check("the buttons are free", G.held == at)
	open_app() local n = count_cars("scooter") G.at = { -1200, -1300, 3 } tap("A") run(2) check("so it is for a new scooter", not G.phone)
	open_app() tap("DPAD_DOWN") tap("A") run(1.5) check("but not for the rest", G.phone)
end
function S.phone_stays()
	G.stuck_phone = true open_app() tap("A") run(5) check("it is not tried for ever", G.phone and logged("the phone did not go away"))
	local at, backs = G.held, G.backs run(2) check("and you have your buttons", G.held == at and G.backs == backs and G.look == "own+helmet")
end
function S.keys()
	open_app() key_tap("SHIFT") run(1) check("shift selects", G.look == "own+helmet")
	key_tap("R") run(0.5) check("R goes back", #G.glass == 0)
	run(1) open_app() key_tap("BACKSPACE") run(0.5) check("so does backspace", #G.glass == 0)
end
-- As in the game: what is held back stays unheard, and the phone under the app gets what is not.
local function phone_too(actions) for _, a in ipairs(actions) do if not G.off[a] then return true end end return false end
local BACK, SELECT, REMINDERS = { 0x308588E6, 0x22A3B800, 0x156F7119 }, { 0x43DBF61F, 0x37933367, 0xC7B5340A },
	{ 0xFBD7B3E6, 0xA4DB0458, 0x6DB8C62F, 0xD596CFB0, 0x771D6E13, 0x7C0162C0 }
function S.never_stuck() -- only the game hears the buttons, and says nothing of those held back
	G.always_off = true
	open_app() game_tap(B) check("back works at once", #G.glass == 0)
	run(1) G.off = {} open_app() game_tap(A) run(4) check("so does select", G.look == "own+helmet")
	run(1) G.off = {} open_app() run(1) G.pressed = true run(1) check("select on the phone too does not start the app anew", #G.glass > 0)
	game_tap(B) G.pressed = true run(0.2) check("nor open it again as it closes", #G.glass == 0)
end
function S.reminders() -- the phone's other buttons do nothing while the app is open
	open_app() for _ = 1, 30 do run(1) check("not for the phone", not phone_too(REMINDERS)) end
end
function S.heard_directly() -- from then on the phone does not get it as well
	open_app() run(0.2) check("at first the phone may have back too", phone_too(BACK))
	tap("B") run(1) open_app() run(0.2) check("then it is ours alone", not phone_too(BACK))
	check("up and down are not the phone's", not phone_too({ DOWN }))
	run(25) check("but nobody is ever stuck", phone_too(BACK) and phone_too(SELECT))
	tap("B") run(0.5) check("back works", #G.glass == 0)
end
function S.pages_turn() -- of the phone's home screen: no way out of the app may keep them from turning
	open_app() check("held while the app is up", G.claimed and G.pages_held)
	tap("B") run(1) check("back", not G.claimed and not G.pages_held)
	open_app() G.pressed = true run(0.5) check("a second press is heard", G.pages_held) tap("B") run(1) check("back after a second press", not G.claimed and not G.pages_held)
	open_app() tap("B") G.pressed = true run(1) check("a press right after closing", not G.pages_held and #G.glass == 0)
	open_app() tap("A") run(2) check("go in service", not G.claimed and not G.pages_held)
	open_app() G.phone = false run(1) check("the phone put away", not G.claimed and not G.pages_held)
	open_app() check("up again", G.claimed) stop("reload") check("a reload", not G.claimed and not G.pages_held and G.tile == nil)
end
function S.told_in_the_log() -- so that a tile that seems dead can be explained
	open_app() check("an opened press", logged("tile pressed, opened"))
	G.pressed = true run(0.5) check("a press while it is open", logged("not opened: it is open"))
	tap("B") run(1) check("nothing wrong yet", not logged("sees no home screen"))
	G.hand, G.home_lost = true, true run(2) check("not at once", not logged("sees no home screen"))
	run(4) check("a phone that VISE lost", logged("sees no home screen"))
	G.home_lost = nil run(2) check("and found again", logged("is seen again"))
	open_app() check("then it opens", #G.glass + #G.panel > 0)
end
function S.up_and_down_at_once() -- also when only the game hears the controller, and nothing was heard from it yet
	on_duty() G.off = {} open_app()
	check("not held back", phone_too({ 0x4403F97F }))
end
function S.held_button() -- one that seems held for good does not keep the app shut
	open_app() G.stuck_phone = true tap("A") G.pad.A = true run(12) G.pad.A = nil
	check("the wait has an end", logged("did not go away")) G.stuck_phone = nil run(1)
	open_app() check("and the app opens again", G.claimed == true)
end
function S.breaks() -- VISE stops a script that raises an error
	open_app() check("up", G.claimed)
	require("scooterfam_glass").tend = function() error("something broke") end
	local ok, why = pcall(run, 0.1)
	check("the error is told", not ok and tostring(why):find("something broke", 1, true))
	check("and the phone is let go", not G.claimed and not G.pages_held)
end
function S.other_backs()
	for _, k in ipairs({ "ESC", "RMB" }) do open_app() key_tap(k) run(1) check(k .. " goes back", #G.glass == 0) end
end
function S.pages() -- every place and car fits on the page
	local Screen, Draw, Cars = require("scooterfam_screen"), require("ui_kit_draw"), require("scooterfam_cars")
	Draw.begin_frame()
	local names = { Places.pickups, Places.dropoffs, Cars }
	for i = 1, math.max(#Places.pickups, #Places.dropoffs, #Cars) do -- too long a word is an error in the pretend drawing library
		local l = {}
		for n, list in ipairs(names) do l[n] = { icon = "pin", name = (list[i] or list[1]).name, line = (list[i] or list[1]).where or "Follow the route" } end
		Screen.page(Draw, { bar = "Job " .. i, cards = { l[1], l[3] }, big = "$1,200", side = "-1200 points", message = "Repair it for the full $1,200", rows = { { "Go Off Duty" } }, selected = 1 })
		Screen.page(Draw, { bar = "Job " .. i, cards = { l[2] }, big = "$50", rows = { { "Go Off Duty" } }, selected = 1 })
	end
	check("places", #Places.pickups == 153 and #Places.dropoffs == 35)
	local called, unnamed = {}, 0
	for _, p in ipairs(Places.pickups) do
		local name = p.say or p.name
		assert(not called[name], name .. " is told twice")
		called[name] = true
		if p.where == nil then unnamed = unnamed + 1 end
		assert(p.where == nil or p.where:find("^o[nf]f? %S") or p.where:find("^in %S"), p.name)
	end
	check("every place is told apart, with its road", unnamed <= 3)
	check("the old places kept their numbers", Places.pickups[1].name == "Vice City Impound" and Places.pickups[66].kind == "easy" and Places.pickups[67].name == "Leonard County Sheriff Lot" and Places.dropoffs[22].name == "New Wave Customs")
	local seen = {}
	for _, l in pairs({ Places.pickups, Places.dropoffs }) do for i, p in ipairs(l) do
		assert(p.number == i and #p.bays >= 1 and p.name ~= "", p.name)
		for _, b in ipairs(p.bays) do assert(#b == 4 and math.abs(b[4]) <= 3.15 and math.abs(b[1]) < 9000 and math.abs(b[2]) < 9000) end end end
	local themes = {}
	for _, c in ipairs(Cars) do
		local key = c.model .. (c.look or "")
		assert(not seen[key], key) seen[key] = true
		assert(c.stash == "trunk" or c.stash == "bed" or c.stash == "van", key)
		for theme in pairs(c.special or {}) do themes[theme] = (themes[theme] or 0) + 1 end
	end
	local used = {}
	for _, p in ipairs(Places.pickups) do if p.theme then used[p.theme] = true check("cars for " .. p.theme, (themes[p.theme] or 0) >= 8) end end
	for theme in pairs(themes) do check("a place for " .. theme, used[theme]) end
	check("cars of every grade", #Cars > 40)
end
-- A job comes in while the last row is chosen: it stays the last row.
function S.rows_change()
	on_duty()
	for _ = 1, 200 do if G.goal then break end run(0.1) end
	open_app() choose(2)
	check("between two jobs", G.goal == nil and said("Given up") ~= nil and #G.glass > 0)
	tap("DPAD_UP")
	for _ = 1, 200 do if G.goal then break end run(0.1) end
	check("the job came in", G.goal ~= nil)
	tap("A") run(0.5)
	check("off duty, and not a job given up", G.look == "own" and G.goal == nil and said("Off duty") ~= nil)
end
-- At a place with a theme: a special car, with its look on before anybody sits in it, and whole.
function S.special()
	local want, seen = nil, 0
	on_duty()
	for _ = 1, 300 do
		for _ = 1, 100 do if G.goal and G.goal:find("Go to ", 1, true) then break end run(0.1) end
		local place = assert(told())
		if place.theme then
			local id, c = fetch() run(3)
			if c.look then
				seen, want = seen + 1, G.goal
				check("it is called by its name", logged("gets the look") ~= nil)
				check("the try is over", G.stored.try_look == 0)
				deliver(id, c)
				check("new parts are no damage", not said("The car is damaged") and G.bank > 1000)
				return
			end
		end
		G.ride = nil open_app() choose(2) close_app() run(1)
	end
	error("no special car came along")
end
-- After the game went down at a first try, that is not tried again.
function S.after_crash()
	check("is off", G.stored.no_glass == 1 and G.stored.no_paint == 1 and G.stored.no_worker == 1 and G.stored.no_look == 1 and not require("scooterfam_world").looks and G.stored.jobs == 7)
	open_app() check("over the picture", #G.panel > 50 and #G.glass == 0) choose(1) run(4)
	local _, c = find("scooter") check("no paint", c and next(c.mods) == nil)
end
function S.harmless() -- the first thing under your thumb never ends a job
	on_duty() run(10) local goal = G.goal open_app() run(1) tap("A") run(1) check("A alone keeps the job", G.goal == goal and G.look == "own+helmet")
end
assert(S[SCENE], SCENE)()
return done
