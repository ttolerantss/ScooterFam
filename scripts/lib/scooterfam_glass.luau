-- Scooter Fam: puts the app on the screen of the phone in your hand. This file belongs in scripts/lib.
--
-- Taken from Patchbay 0.69.1 (patchbay_screen.luau and the phone part of patchbay.luau), Copyright (c) 2026 abyssalcurse, MIT license
-- (see THIRD_PARTY.md), by way of PROBER, with changes. Patchbay credits Palmshift and Phone Kit, by way of Leonida Exchange (MIT),
-- for the method, and sylvester's VICEHUSTLING for first measuring where the display is.
--
-- While the app is open, the phone object shows a surface of ours in place of its home screen. When that cannot be, as in a car
-- where no phone is in the hand, the page is laid over the picture where the phone's display is.

local Glass = { id = nil, ent = nil, own = nil, draws = 0, missed = 0, fails = 0, used = -1, leaving = nil, warmed = 0, on = true }
local FORMAT = 28 -- 8 bits each of red, green, blue and alpha

-- Patchbay's author saw NVIDIA's driver give up when a full first picture went to a new surface.
-- So the first pictures of a session are one single piece.
Glass.GENTLE = 16 -- pictures
Glass.WATCH = 8 -- seconds until the app counts as safely on the phone

local kit = nil
local round = function(n) return math.floor(n + 0.5) end

-- given: call, alive, player, clock, log, W and H of the page, sprite and sig of the drawing call, most pieces a frame, and trying,
-- which is told true just before the first picture and false when all has gone well.
function Glass.start(given) kit = given end

---------------------------------------------------------------- the phone in the hand

local held, look_at = nil, 0

function Glass.phone()
	if held ~= nil and kit.clock() < look_at and kit.alive(held) then return held end
	held, look_at = nil, kit.clock() + 0.5
	local me = kit.player()
	if me == nil then return nil end
	local ok, model = kit.call("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", me)
	if not ok or type(model) ~= "number" or model == 0 then return nil end
	for _, name in ipairs({ "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" }) do
		local ok1, ent = kit.call(name, "h->h", me)
		if ok1 and kit.alive(ent) then
			local ok2, this = kit.call("ENTITY::GET_ENTITY_MODEL", "h->u32", ent)
			if ok2 and this == model then
				held = ent
				return ent
			end
		end
	end
	return nil
end

---------------------------------------------------------------- the surface

local function target_of(ent)
	local ok, id = kit.call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", ent, 0)
	if ok and type(id) == "number" then return id end
	return nil
end

local function show(ent, id)
	local ok, done = kit.call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", ent, 0, id)
	return ok and done == 1
end

-- Gives the phone its own screen back. The surface itself is let go a moment later, once nothing can still be using it.
function Glass.release()
	if Glass.id == nil then return end
	if kit.alive(Glass.ent) then show(Glass.ent, Glass.own) end
	if Glass.leaving == nil then Glass.leaving = kit.clock() + 0.6 end
end

function Glass.works() return Glass.on and Glass.fails < 2 end

-- Whether there is a surface for this phone to draw on now.
function Glass.take(ent)
	if not Glass.works() then return false end
	if Glass.id ~= nil and Glass.leaving == nil and Glass.ent == ent then return true end
	if Glass.id ~= nil then
		Glass.release()
		return false
	end
	local own = target_of(ent)
	if own == nil or own <= 0 then
		-- A phone that was only just taken out has no screen yet, so it is asked again for a while.
		Glass.waits = (Glass.waits or 0) + 1
		if Glass.waits == 120 then
			Glass.fails = 2
			kit.log("the phone's own screen is not found (" .. tostring(own) .. "): the app goes over the picture")
		end
		return false
	end
	Glass.waits = 0
	local ok, id = kit.call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", kit.W * 2, kit.H * 2, FORMAT, false)
	if not ok or type(id) ~= "number" or id <= 0 then
		Glass.fails = Glass.fails + 1
		kit.log("no surface for the phone's screen")
		return false
	end
	Glass.id, Glass.ent, Glass.own, Glass.draws, Glass.missed = id, ent, own, 0, 0
	return true
end

-- A tick without a new picture: what is on the phone stays.
function Glass.hold() Glass.used = kit.clock() end

-- Every tick, after drawing: gives the screen back when the app did not use it, and tidies up behind it.
function Glass.tend()
	if Glass.since ~= nil and kit.clock() - Glass.since > Glass.WATCH then
		Glass.since = nil
		kit.trying(false)
	end
	if Glass.id == nil then return end
	if Glass.leaving == nil then
		if Glass.used ~= kit.clock() then Glass.release() end
		return
	end
	if kit.alive(Glass.ent) and target_of(Glass.ent) == Glass.id then show(Glass.ent, Glass.own) end
	if kit.clock() >= Glass.leaving then
		kit.call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", Glass.id)
		Glass.id, Glass.ent, Glass.own, Glass.leaving = nil, nil, nil, nil
	end
end

-- When the mod is unloaded the surface is left to the game: letting go of it at once could pull it from under the phone.
function Glass.leave()
	if Glass.id ~= nil and kit.alive(Glass.ent) then show(Glass.ent, Glass.own) end
end

---------------------------------------------------------------- drawing

-- Runs paint(Draw, 0, 0), which draws the page laid out flat, and returns the pieces instead of drawing them.
function Glass.record(Draw, paint)
	local state = Draw.state
	local backend, kept, count = state.backend, state.record, state.count
	state.backend, state.record, state.count = "record", {}, 0
	local ok, why = pcall(paint)
	local out = state.record
	state.backend, state.record, state.count = backend, kept, count
	if not ok then return nil, tostring(why) end
	return out
end

function Glass.draw(ent, pieces)
	Glass.used = kit.clock()
	if Glass.warmed == 0 and Glass.since == nil then
		Glass.since = kit.clock()
		kit.trying(true)
	end
	local ok, monitor = kit.call("HUD::GET_DEFAULT_SCRIPT_RENDERTARGET_RENDER_ID", "->i32")
	if not ok or type(monitor) ~= "number" or not kit.call("HUD::SET_TEXT_RENDER_ID", "i32->", Glass.id) then
		Glass.fails = 2
		kit.log("the phone's screen cannot be drawn on")
		return
	end
	local gentle, W, H = Glass.warmed < Glass.GENTLE, kit.W, kit.H
	for i = 1, gentle and 1 or math.min(#pieces, kit.most) do
		local p = pieces[i]
		if not kit.call(kit.sprite, kit.sig, p[10], p[11], (p[2] + p[4] / 2) / W, (p[3] + p[5] / 2) / H, p[4] / W, p[5] / H, 0,
			round(p[6]), round(p[7]), round(p[8]), round(p[9] * 255), p[12], p[13], p[14], p[15]) then break end
	end
	-- Always hand drawing back to the monitor: other mods and the game draw there.
	kit.call("HUD::SET_TEXT_RENDER_ID", "i32->", monitor)
	if gentle then
		Glass.warmed = Glass.warmed + 1
		return
	end
	Glass.draws = Glass.draws + 1
	-- The first frames are drawn unseen, so the phone never shows an empty surface. The game puts its own
	-- screen back now and then, so ours is set again every frame.
	if Glass.draws < 3 then return end
	if show(ent, Glass.id) or target_of(ent) == Glass.id then
		Glass.missed = 0
		if not Glass.said then
			Glass.said = true
			kit.log("the app runs on the phone's own screen")
		end
	else
		Glass.missed = Glass.missed + 1
		if Glass.missed > 30 then
			Glass.fails = 2
			kit.log("the phone did not take the app's screen: the app goes over the picture")
			Glass.release()
		end
	end
end

---------------------------------------------------------------- over the picture

-- The display's edges in metres from the phone's middle, and where the display usually is on the screen (corners clockwise from
-- the top left, 0..1) when the phone is in neither hand.
local FACE = { left = -0.0388, right = 0.0410, bottom = -0.0583, top = 0.0808 }
local USUAL = { 0.4107, 0.1722, 0.5968, 0.1893, 0.5446, 0.8315, 0.3544, 0.7827 }

local function project(ent, side, up)
	local ok, x, y, z = kit.call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", ent, side, 0, up)
	if not ok or type(z) ~= "number" then return nil end
	local bx, by = buffer.create(4), buffer.create(4)
	local ok2, on = kit.call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", x, y, z, bx, by)
	if not ok2 or on ~= true then return nil end
	return buffer.readf32(bx, 0), buffer.readf32(by, 0)
end

local function corners(ent)
	if ent ~= nil then
		local q, whole = {}, true
		for _, c in ipairs({ { FACE.left, FACE.top }, { FACE.right, FACE.top }, { FACE.right, FACE.bottom }, { FACE.left, FACE.bottom } }) do
			local x, y = project(ent, c[1], c[2])
			if x == nil then whole = false break end
			table.insert(q, x)
			table.insert(q, y)
		end
		-- Only a display of some size, the right way up, counts.
		if whole and q[3] - q[1] > 0.03 and q[8] - q[2] > 0.08 then return q end
	end
	return USUAL
end

-- w, h: the size of the picture in pixels.
function Glass.over(ent, pieces, w, h)
	local q, W, H, left = corners(ent), kit.W, kit.H, kit.most
	-- The display leans, so big flat pieces go down as strips that follow its edges: as thin as there is room for.
	local thin = 8
	local function cuts(p) return p[1] == "rect" and p[5] > thin * 1.5 and p[4] > 12 and math.ceil(p[5] / thin) or 1 end
	while thin < 96 do
		local all = 0
		for _, p in ipairs(pieces) do all = all + cuts(p) end
		if all <= left then break end
		thin = thin + 4
	end
	local function at(u, v)
		local tx, ty = q[1] + (q[3] - q[1]) * u, q[2] + (q[4] - q[2]) * u
		local bx, by = q[7] + (q[5] - q[7]) * u, q[8] + (q[6] - q[8]) * u
		return (tx + (bx - tx) * v) * w, (ty + (by - ty) * v) * h
	end
	for _, p in ipairs(pieces) do
		local px, py, pw, ph = p[2], p[3], p[4], p[5]
		local strips = cuts(p)
		for i = 1, strips do
			local v, half, mid = (py + (i - 0.5) * ph / strips) / H, ph / strips / H / 2, (px + pw / 2) / W
			local x1, y1 = at(px / W, v)
			local x2, y2 = at((px + pw) / W, v)
			local x3, y3 = at(mid, v - half)
			local x4, y4 = at(mid, v + half)
			left = left - 1
			if left < 0 then return end
			-- The game turns pieces anticlockwise, screen angles run clockwise: hence the minus.
			kit.call(kit.sprite, kit.sig, p[10], p[11], (x1 + x2) / 2 / w, (y1 + y2) / 2 / h, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / w,
				(math.sqrt((x4 - x3) ^ 2 + (y4 - y3) ^ 2) + (strips > 1 and 1 or 0)) / h, -math.atan2(y2 - y1, x2 - x1),
				round(p[6]), round(p[7]), round(p[8]), round(p[9] * 255), p[12], p[13], p[14], p[15])
		end
	end
end

return Glass
