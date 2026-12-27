-- From PROBER (same author). Stands in for VISE's ui_kit_draw, which plain Lua cannot read. Same calls, same pieces, with VISE's own font and shapes.
local Kit = require("ui_kit_font")
local Draw = { GAME = { native = "SPRITE", sig = "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->", max_per_frame = 360 } }
local state = { backend = nil, record = {}, count = 0, skipped = false }
Draw.state, Draw.begun = state, 0
Draw.backend = function() return state.backend end
Draw.width, Draw.height = function() return 1920 end, function() return 1080 end
Draw.set_screen = function(w, h) assert(w == 1920 and h == 1080) end
Draw.begin_frame = function() state.backend, state.count, Draw.begun = G.backend or "game", 0, Draw.begun + 1 end
local AW, AH = Kit.width, Kit.height
local index = {} -- as VISE's library: made once per font
for _, f in ipairs(Kit.fonts) do
	index[f] = {}
	for i = 1, #f.glyphs, 7 do index[f][f.glyphs[i]] = i end
end
local function piece(x, y, w, h, c, r, key, turn, kind)
	if w <= 0 or h <= 0 then return end
	c = c or { 255, 255, 255, 1 }
	state.count = state.count + 1
	local p = { kind or "piece", x, y, w, h, c[1], c[2], c[3], c[4] or 1, key or "0xA71A5", 7, r[1] / AW, r[2] / AH, r[3] / AW, r[4] / AH, turn or 0 }
	if state.backend == "record" then table.insert(state.record, p) else table.insert(G.panel, p) end
end
local function shape(name, i)
	local s = assert(Kit.shapes[name], name)
	return { s[1] + i, s[2] + i, s[1] + s[3] - i, s[2] + s[4] - i }
end
Draw.rect = function(x, y, w, h, c, turn) piece(x, y, w, h, c, shape("white", 2), nil, turn, "rect") end
Draw.line = function(x1, y1, x2, y2, thick, c)
	local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	Draw.rect((x1 + x2) / 2 - len / 2, (y1 + y2) / 2 - thick / 2, len, thick, c, math.deg(math.atan2(y2 - y1, x2 - x1)))
end
Draw.shape = function(name, x, y, w, h, c, turn) piece(x, y, w, h, c, shape(name, 0), nil, turn) end
-- The buttons: a disc with letters.
Draw.icon = function(name, x, y, w, h)
	local face = assert(({ btn_x = "X", btn_dpad_left = "+", btn_dpad_right = "+" })[name], name)
	Draw.shape("circle", x, y, w, h, { 249, 249, 249, 1 })
	Draw.text(face, x + w / 2, y + h * 0.14, { size = h * 0.66, face = "heavy", color = { 28, 28, 33, 1 }, align = "center" })
	return true
end
Draw.picture = function(path, name) assert(io.open(G.folder .. "/" .. path, "rb")):close() return { key = "LOGO", name = name } end
Draw.image = function(p, x, y, w, h, c, uv) uv = uv or { 0, 0, 1, 1 } piece(x, y, w, h, c, { uv[1] * AW, uv[2] * AH, uv[3] * AW, uv[4] * AH }, p.key, nil, "image") end
Draw.round_rect = function(x, y, w, h, r, c)
	r = math.min(r, w / 2, h / 2)
	local s = Kit.shapes.circle
	local half = s[3] / 2
	for i = 0, 3 do
		local qx, qy = i % 2, math.floor(i / 2)
		piece(x + qx * (w - r), y + qy * (h - r), r, r, c, { s[1] + qx * half, s[2] + qy * half, s[1] + (qx + 1) * half, s[2] + (qy + 1) * half })
	end
	Draw.rect(x + r, y, w - 2 * r, h, c)
	Draw.rect(x, y + r, r, h - 2 * r, c)
	Draw.rect(x + w - r, y + r, r, h - 2 * r, c)
end
Draw.text = function(value, x, y, o)
	assert(type(value) == "string")
	local face, font = o.face or "plain", nil
	for _, f in ipairs(Kit.fonts) do
		if f.face == face and (font == nil or font.size < o.size * 0.95) then font = f end
	end
	local k, at, wide = o.size / font.size, index[font], 0
	for i = 1, #value do wide = wide + font.glyphs[at[string.byte(value, i)] + 6] * k end
	assert(o.max_width == nil or wide <= o.max_width, "too long: " .. value)
	if o.align == "right" then x = x - wide elseif o.align == "center" then x = x - wide / 2 end
	if o.measure then return wide, o.size end
	for i = 1, #value do
		local n = at[string.byte(value, i)]
		local g = font.glyphs
		if string.byte(value, i) ~= 32 then
			piece(x + g[n + 5] * k, y - font.pad * k, g[n + 3] * k, g[n + 4] * k, o.color, { g[n + 1], g[n + 2], g[n + 1] + g[n + 3], g[n + 2] + g[n + 4] })
		end
		x = x + g[n + 6] * k
	end
	return wide, o.size
end
Draw.measure = function(value, size, face) return (Draw.text(value, 0, 0, { size = size, face = face, measure = true })) end
Draw.end_frame = function() end
return Draw
