-- PHONE TILE: one app's tile on the phone's home screen, for VISE Luau. It lives well with other apps and with several pages.
--
--   local Tile = require("phone_tile")
--   local tile = Tile.new({
--     name = "my_app", label = "My App", picture = "my_app/tile.png",
--     on_open = function() ... end,          -- the tile was pressed. Return false (and why, for the log) when the app does not open now.
--     log = function(text) ... end,          -- optional
--   })
--   tile:tick(dt)      every tick
--   tile:claim()       every tick while your own screen is up over the phone
--   tile:release()     on EVERY way out: back, phone put away, error, unload
--   tile:remove()      on unload
--
-- What it takes care of (read in VISE 1.1.0, docs/PHONE.md tells more):
-- * A pressed tile stops the pages of the home screen from turning until the app lets go. A press that the phone hears while the
--   app is open stops them a second time, which the first release does not end. So release() always says it twice.
-- * overlay_set does not raise an error when it fails, it returns false. So the answer is looked at.
-- * Taken out again within 1.5 seconds of being put away, the phone is lost to VISE (1.1.0 and 1.2.0, its pull request 582): tiles and
--   pages are dead until it is put away once more. So for a moment after it is put away its button does nothing.
-- * VISE holds 32 apps of all mods together. When it is full that is told once, and tried again now and then.
-- * Every press that arrives is told in the log, with what became of it. A press with no line never got here: VISE did not pass it on.
-- * Your tile can be on another page. Never take "not in home_apps()" for "gone": only app_poll's not_found means that.

local Tile = {}
Tile.__index = Tile

local PHONE_BUTTON, REST = 0x4CF871D0, 2.2 -- what takes the phone out, and the seconds it rests: 2.15 was never too soon
local FULL_WAIT, CLOSED_WAIT, OPEN_WAIT = 30, 5, 1

function Tile.new(app)
	assert(type(app.name) == "string" and type(app.label) == "string" and type(app.on_open) == "function", "phone_tile: name, label and on_open are needed")
	return setmetatable({ app = app, id = nil, key = app.icon, wait = 2, why = "", claimed = false }, Tile)
end

local function phone()
	local ui = vise.gameui
	return type(ui) == "table" and type(ui.phone) == "table" and ui.phone or nil
end

function Tile:say(why, text)
	if self.why == why then return end
	self.why = why
	if self.app.log ~= nil then self.app.log(text) end
end

function Tile:is_open()
	local p = phone()
	if p == nil or type(p.is_open) ~= "function" then return false end
	local ok, open = pcall(p.is_open)
	return ok and open == true
end

local function add(self, p)
	self.wait = self:is_open() and OPEN_WAIT or CLOSED_WAIT
	if self.key == nil then
		local ok, key, why = pcall(vise.gameui.picture_load, self.app.picture, self.app.name .. "_tile")
		if not ok or key == nil or key == false then
			return self:say("icon", "no icon: " .. tostring(why or key))
		end
		self.key = key
	end
	local ok, id, why = pcall(p.app_add, self.app.name, self.app.label, self.key)
	if ok and type(id) == "number" then
		self.id = id
		return self:say("added", "phone tile added")
	end
	why = tostring(why or id)
	if why == "out_of_memory" then
		self.wait = FULL_WAIT
		return self:say(why, "the phone has no room for another app: VISE holds 32 of all mods together")
	end
	self:say(why, "phone tile: waiting for the phone (" .. why .. ")")
end

-- The home screen is emptied when the phone goes away: a clear that no fill follows, some time before the home itself is gone.
local function guard(self, p, dt)
	if type(p.screen_state) ~= "function" then return end
	local ok, state = pcall(p.screen_state)
	if not ok or type(state) ~= "table" then return end
	if state.home_active and not state.home_fill_active then
		self.filled = true
	elseif self.filled then
		self.filled = false
		if state.home_active then self.rest = REST end
	end
	if (self.rest or 0) <= 0 then return end
	self.rest = self.rest - dt
	pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, PHONE_BUTTON, false)
end

function Tile:tick(dt)
	local p = phone()
	if p == nil then return end
	guard(self, p, dt)
	if self.id == nil then
		self.wait = self.wait - dt
		if self.wait <= 0 then add(self, p) end
		return
	end
	local ok, pressed, why = pcall(p.app_poll, self.id)
	if not ok then return end
	if pressed == self.id then
		-- A press that opens nothing must not keep the pages from turning.
		local opened, reason = self.app.on_open()
		if self.app.log ~= nil then
			self.app.log(opened == false and "phone tile pressed, not opened: " .. tostring(reason or "no reason given") or "phone tile pressed, opened")
		end
		if opened == false and not self.claimed then self:release() end
	elseif why == "not_found" then
		self.id, self.claimed, self.wait = nil, false, 0
	end
end

-- Tells VISE that your own screen is over the home screen: the pages stay, and other apps keep off. The home screen forgets it
-- whenever it builds itself anew, so it is said again then, unless another app has it.
function Tile:claim()
	local p = phone()
	if self.id == nil or p == nil or type(p.overlay_set) ~= "function" then return false end
	if self.claimed and type(p.screen_state) == "function" then
		local ok, state = pcall(p.screen_state)
		if not ok or type(state) ~= "table" or not state.home_active or state.native_overlay_busy then return true end
	end
	local ok, yes = pcall(p.overlay_set, self.id, true, self.app.label)
	self.claimed = ok and yes == true
	return self.claimed
end

-- Lets go of the phone. Safe to call at any time, and more often than needed: it only ends what is this app's own.
function Tile:release()
	local p = phone()
	self.claimed = false
	if self.id == nil or p == nil or type(p.overlay_set) ~= "function" then return end
	pcall(p.overlay_set, self.id, false) -- the screen
	pcall(p.overlay_set, self.id, false) -- and a press that was heard while it was up
end

function Tile:remove()
	self:release()
	local p = phone()
	if self.id ~= nil and p ~= nil then pcall(p.app_remove, self.id) end
	self.id = nil
end

return Tile
