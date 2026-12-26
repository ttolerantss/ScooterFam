-- CAT AND MOUSE: in service > job assigned > go to job place (number) > end job > get paid > next job.
-- This file belongs in scripts/lib. It knows nothing about any app: no game calls, no names, no screens.
-- The app hands it places, steps and what to do at each moment. See README.md and docs/SYSTEM.md.
--
-- Written in plain Lua on purpose, so that it runs outside the game too (tests/run_test.py).

local CatAndMouse = { version = 1 }

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

---------------------------------------------------------------- helpers any app can use

function CatAndMouse.distance(x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	return sqrt(dx * dx + dy * dy)
end

-- share: 0 (smallest job) to 1 (biggest). Rounded to tens, and never outside the band.
function CatAndMouse.pay_for(low, high, share)
	if share ~= share then share = 0 end
	share = max(0, min(1, share))
	return max(low, min(high, floor((low + (high - low) * share) / 10 + 0.5) * 10))
end

-- Picks one of the nearest places that was not used lately. recent: numbers, newest last.
function CatAndMouse.pick_near(places, x, y, recent, how_many, least, random)
	local skip, list = {}, {}
	for _, number in ipairs(recent or {}) do skip[number] = true end
	for _, p in ipairs(places) do
		local far = CatAndMouse.distance(x, y, p.x, p.y)
		if not skip[p.number] and far >= (least or 0) then table.insert(list, { far = far, place = p }) end
	end
	if #list == 0 then
		-- All were used lately: better one again than none.
		for _, p in ipairs(places) do table.insert(list, { far = CatAndMouse.distance(x, y, p.x, p.y), place = p }) end
	end
	if #list == 0 then return nil end
	table.sort(list, function(a, b)
		if a.far ~= b.far then return a.far < b.far end
		return a.place.number < b.place.number
	end)
	return list[(random or math.random)(1, min(how_many or 5, #list))].place
end

---------------------------------------------------------------- a shift

local Shift = {}
Shift.__index = Shift

-- app:
--   steps      list of { id, text, at, enter, tick, leave, limit, late, pays }. The road of every job.
--   assign     function(shift) -> job, or nil and why. A job is a table with at least number (of the place) and pay.
--   pay        function(amount, job) -> true when the money was given, false when surely not.
--   where      function() -> x, y, z of the player, or nil.
--   interrupt  function() -> nil, or a reason and "job" (this job is lost) or "service" (the shift ends).
--   gap        seconds between two jobs, { least, most }.
--   keep       how many places are not given again at once.
--   on         { service_start, service_end, assigned, step, paid, owed, failed, job_end, error }, all optional.
function CatAndMouse.new(app)
	assert(type(app) == "table" and type(app.steps) == "table" and #app.steps > 0, "cat_and_mouse: steps are missing")
	assert(type(app.assign) == "function" and type(app.pay) == "function", "cat_and_mouse: assign and pay are needed")
	local ids, pays = {}, false
	for i, s in ipairs(app.steps) do
		assert(type(s.id) == "string" and ids[s.id] == nil, "cat_and_mouse: every step needs an id of its own")
		assert(s.at ~= nil or s.tick ~= nil, "cat_and_mouse: step " .. s.id .. " can never end")
		ids[s.id], pays = i, pays or s.pays == true
	end
	return setmetatable({ app = app, ids = ids, pays_early = pays, state = "off", job = nil, wait = 0, recent = {}, owed = 0, retry = 0,
		done = 0, lost = 0, earned = 0, busy = false, stopping = nil }, Shift)
end

function Shift:tell(name, ...)
	local f = self.app.on and self.app.on[name]
	if f == nil then return end
	local ok, why = pcall(f, ...)
	if not ok and name ~= "error" then self:tell("error", name, tostring(why)) end
end

function Shift:in_service() return self.state ~= "off" end

function Shift:step()
	return self.job ~= nil and self.app.steps[self.job.step] or nil
end

-- What the player should do now, or nil.
function Shift:text()
	local s = self:step()
	if s == nil then return nil end
	if type(s.text) == "function" then
		local ok, text = pcall(s.text, self.job)
		return ok and text or nil
	end
	return s.text
end

function Shift:start()
	if self.state ~= "off" then return false end
	self.done, self.lost, self.earned = 0, 0, 0
	self.state, self.wait = "waiting", self:gap()
	self:tell("service_start")
	return true
end

function Shift:gap()
	local g = self.app.gap or { 3, 6 }
	local r = self.app.random or math.random
	return g[1] + (g[2] - g[1]) * r(0, 100) / 100
end

-- To be undone when this job ends, however it ends. The last one goes first. Returns a function that takes it off the list.
function Shift:own(undo)
	local job = assert(self.job, "cat_and_mouse: there is no job to own this")
	local entry = { undo = undo }
	table.insert(job.owned, entry)
	return function() entry.undo = nil end
end

function Shift:leave_step(why)
	local s = self:step()
	if s ~= nil and s.leave ~= nil and self.job.inside then
		self.job.inside = false
		local ok, err = pcall(s.leave, self.job, why)
		if not ok then self:tell("error", s.id .. " leave", tostring(err)) end
	end
end

-- kind: "done", "failed" or "stopped"
function Shift:close(kind, why)
	local job = self.job
	if job == nil then return end
	self:leave_step(kind)
	for i = #job.owned, 1, -1 do
		local undo = job.owned[i].undo
		if undo ~= nil then
			local ok, err = pcall(undo, kind)
			if not ok then self:tell("error", "undo", tostring(err)) end
		end
	end
	self.job, job.owned = nil, {}
	if kind == "done" then self.done = self.done + 1 elseif kind == "failed" then self.lost = self.lost + 1 end
	if self.state ~= "off" then self.state, self.wait = "waiting", self:gap() end
	if kind == "failed" then self:tell("failed", job, why) end
	self:tell("job_end", job, kind, why)
end

-- Pays a job once. When the call breaks nobody knows whether the money came, so it is not tried again.
function Shift:settle(job)
	if job.settled then return end
	job.settled = true
	local amount = floor((job.pay or 0) + 0.5)
	if amount <= 0 then return end
	local ok, given = pcall(self.app.pay, amount, job)
	if not ok then
		self:tell("error", "pay", tostring(given))
	elseif given == true then
		self.earned = self.earned + amount
		self:tell("paid", job, amount)
	else
		self.owed, self.retry = self.owed + amount, 5
		self:tell("owed", job, amount)
	end
end

function Shift:enter_step(i)
	local job = self.job
	job.step, job.time, job.inside = i, 0, true
	local s = self.app.steps[i]
	self:tell("step", job, s)
	if s.enter ~= nil and self.job == job then
		local ok, err = pcall(s.enter, job)
		if not ok then
			self:tell("error", s.id .. " enter", tostring(err))
			self:close("failed", "Something went wrong")
		end
	end
end

function Shift:advance(to)
	local job, s = self.job, self:step()
	self:leave_step("next")
	if s.pays then self:settle(job) end
	local i = to and self.ids[to] or job.step + 1
	if self.app.steps[i] ~= nil then return self:enter_step(i) end
	if not self.pays_early then self:settle(job) end
	self:close("done")
end

-- Ends the shift. Safe at any moment, also from within a step or when the script is unloaded.
function Shift:stop(why)
	if self.state == "off" then return false end
	if self.busy then
		self.stopping = why or "stopped"
		return true
	end
	self.state = "off"
	self:close("stopped", why)
	self:tell("service_end", why or "stopped")
	return true
end

-- Gives this job up and stays in service.
function Shift:fail(why)
	if self.job == nil then return false end
	if self.busy then
		self.job.failing = why or "Failed"
		return true
	end
	self:close("failed", why or "Failed")
	return true
end

function Shift:arrived(s)
	if self.app.where == nil then return false end
	local x, y, z, r = s.at(self.job)
	local px, py, pz = self.app.where()
	if x == nil or px == nil then return false end
	return CatAndMouse.distance(px, py, x, y) <= (r or 8) and math.abs(pz - z) <= (s.high or 10)
end

function Shift:assign()
	local ok, job, why = pcall(self.app.assign, self)
	if not ok then
		self:tell("error", "assign", tostring(job))
		job = nil
	end
	if type(job) ~= "table" or type(job.number) ~= "number" then
		self.wait, self.none = 5, ok and why or "No job"
		return
	end
	self.none = nil
	job.owned, job.data, job.settled, job.step, job.time = {}, job.data or {}, false, 1, 0
	job.nth = self.done + self.lost + 1
	table.insert(self.recent, job.number)
	while #self.recent > (self.app.keep or 6) do table.remove(self.recent, 1) end
	self.job, self.state = job, "job"
	self:tell("assigned", job)
	if self.job == job then self:enter_step(1) end
end

function Shift:run(dt)
	if self.owed > 0 then
		self.retry = self.retry - dt
		if self.retry <= 0 then
			local amount = self.owed
			self.owed, self.retry = 0, 5
			local ok, given = pcall(self.app.pay, amount, nil)
			if ok and given == true then
				self.earned = self.earned + amount
				self:tell("paid", nil, amount)
			elseif ok then
				self.owed = amount
			else
				self:tell("error", "pay", tostring(given))
			end
		end
	end
	if self.app.interrupt ~= nil then
		local ok, why, what = pcall(self.app.interrupt)
		if not ok then
			self:tell("error", "interrupt", tostring(why))
		elseif why ~= nil then
			if what == "service" then self.stopping = why return end
			if self.job ~= nil then return self:close("failed", why) end
			return
		end
	end
	if self.job == nil then
		self.wait = self.wait - dt
		if self.wait <= 0 then self:assign() end
		return
	end
	local job, s = self.job, self:step()
	job.time = job.time + dt
	if s.limit ~= nil and job.time > s.limit then return self:close("failed", s.late or "Too late") end
	local ok, answer, more
	if s.tick ~= nil then ok, answer, more = pcall(s.tick, job, dt) else ok, answer = pcall(self.arrived, self, s) end
	if not ok then
		self:tell("error", s.id, tostring(answer))
		return self:close("failed", "Something went wrong")
	end
	if job.failing ~= nil then return self:close("failed", job.failing) end
	if self.stopping ~= nil or self.job ~= job then return end
	if answer == true or answer == "next" then
		self:advance()
	elseif answer == "fail" then
		self:close("failed", more or "Failed")
	elseif answer == "go" then
		if self.ids[more] == nil then return self:close("failed", "No step " .. tostring(more)) end
		self:advance(more)
	end
end

-- Every tick of the script. dt in seconds.
function Shift:tick(dt)
	if self.state == "off" then return end
	self.busy = true
	local ok, err = pcall(self.run, self, dt)
	self.busy = false
	if not ok then self:tell("error", "run", tostring(err)) end
	if self.stopping ~= nil then
		local why = self.stopping
		self.stopping = nil
		self:stop(why)
	elseif self.job ~= nil and self.job.failing ~= nil then
		self:close("failed", self.job.failing)
	end
end

return CatAndMouse
