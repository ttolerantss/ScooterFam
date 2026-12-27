-- Scooter Fam: points for what you do on the scooter, and the stars of a job. This file belongs in scripts/lib.
-- It makes no game calls: the app tells it each tick what the scooter does.

local Skill = {}
Skill.__index = Skill
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

-- Seconds in the air, name, points. The longest that fits counts.
Skill.JUMPS = { { 1.8, "Huge air", 200 }, { 1.1, "Big air", 120 }, { 0.6, "Jump", 60 }, { 0.25, "Hop", 25 } }
Skill.SPIN = 100 -- for every half turn in the air
Skill.CLOSE = 40 -- past moving traffic, without touching it
Skill.FAST, Skill.FAST_FOR, Skill.FAST_PAYS = 8, 6, 20 -- meters a second, for seconds, points
Skill.LINK = 4 -- seconds to add the next trick to a run
Skill.SETTLE = 0.35 -- seconds you must stay on after landing

-- on: trick(name, points, times), bank(points), bail(points lost)
function Skill.new(on)
	return setmetatable({ on = on, raw = 0, tricks = 0, left = 0, up = 0, spin = 0, fast = 0, landed = nil, heading = nil, close = 0 }, Skill)
end

-- Every trick of a run after the first is worth a quarter more for the whole run, up to double.
function Skill:times() return min(2, 1 + 0.25 * max(0, self.tricks - 1)) end
function Skill:run() return floor(self.raw * self:times() + 0.5) end

function Skill:add(name, points)
	self.raw, self.tricks, self.left = self.raw + points, self.tricks + 1, Skill.LINK
	self.on.trick(name, points, self:times())
end

function Skill:clear()
	self.raw, self.tricks, self.left, self.up, self.spin, self.fast, self.landed, self.heading = 0, 0, 0, 0, 0, 0, nil, nil
end

function Skill:bank()
	local points = self:run()
	self:clear()
	if points > 0 then self.on.bank(points) end
end

function Skill:bail()
	local points = self:run()
	local said = points > 0 or self.landed ~= nil or self.up >= 0.25
	self:clear()
	if said then self.on.bail(points) end
end

-- s: riding, air, fell, heading (radians), speed (meters a second), close (just went past traffic)
function Skill:tick(dt, s)
	if s.fell then return self:bail() end
	if not s.riding then
		if self.up >= 0.25 or self.landed ~= nil then return self:bail() end -- off in the middle of a trick
		return self:bank()
	end
	if s.air then
		-- Standing still and being put down is not a jump.
		if self.up > 0 or s.speed >= 2 then
			if self.up > 0 and self.heading ~= nil and s.heading ~= nil then
				local turn = (s.heading - self.heading + math.pi) % (2 * math.pi) - math.pi
				self.spin = self.spin + turn
			end
			self.up = self.up + dt
		end
	elseif self.up > 0 then
		local up, half = self.up, floor((abs(self.spin) * 180 / math.pi + 30) / 180)
		self.up, self.spin = 0, 0
		if up >= 0.25 and up < 12 then self.landed = { up = up, half = half, wait = Skill.SETTLE } end
	end
	self.heading = s.heading
	if self.landed ~= nil and self.up == 0 then
		self.landed.wait = self.landed.wait - dt
		if self.landed.wait <= 0 then
			local l = self.landed
			self.landed = nil
			for _, j in ipairs(Skill.JUMPS) do
				if l.up >= j[1] then
					self:add(l.half > 0 and j[2] .. " " .. l.half * 180 or j[2], j[3] + l.half * Skill.SPIN)
					break
				end
			end
		end
	end
	self.close = max(0, self.close - dt)
	if s.close and self.close == 0 then
		self.close = 1
		self:add("Close one", Skill.CLOSE)
	end
	self.fast = s.speed >= Skill.FAST and self.fast + dt or 0
	if self.fast >= Skill.FAST_FOR then
		self.fast = 0
		self:add("Flat out", Skill.FAST_PAYS)
	end
	if self.tricks > 0 and self.up == 0 and self.landed == nil then
		self.left = self.left - dt
		if self.left <= 0 then self:bank() end
	end
end

---------------------------------------------------------------- the car, the pay and the stars

Skill.FREE = 0.9 -- down to this much of the car's health nothing is taken off
Skill.COST = 1200 -- points for a car that is quite broken

-- 0: fine, 1: as broken as a car can be. whole: what is left of its health at the start, 0 to 1. A repaired car is whole again.
function Skill.hurt(whole)
	if whole == nil or whole ~= whole or whole >= Skill.FREE then return 0 end
	return min(1, (Skill.FREE - max(0, whole)) / Skill.FREE)
end

-- Up to half the pay goes, in tens, and never below least.
function Skill.pay(full, hurt, least)
	return max(min(least, full), floor(full * (1 - 0.5 * hurt) / 10 + 0.5) * 10)
end

function Skill.points(tricks, hurt) return tricks - floor(Skill.COST * hurt + 0.5) end

-- A job brought in without tricks or damage is 4 stars. 400 points make it 5, damage brings it down to 1.
function Skill.stars(points) return max(1, min(5, 4 + points / 400)) end

return Skill
