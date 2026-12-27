-- Scooter Fam: what the app looks like. This file belongs in scripts/lib.
--
-- Built the way the game's own Scooter Bros app is: a black page, a slim title bar, a few tall cards with one icon and one name each,
-- a white line around what is chosen, and one very large word or number where it matters. Sizes are the game's, from its 864 wide page
-- to our 330. The wordmark, roads and icons are drawn for this mod (tools/make_art.py), and VISE's drawing library takes the letters
-- from the running game. No picture or font of the game is in here.

local Art = require("scooterfam_art")

local Screen = { art = nil, square = false }

local TEAL, BLACK, BAR, CARD = { 34, 232, 205, 1 }, { 0, 0, 0, 1 }, { 40, 40, 52, 1 }, { 32, 32, 44, 1 }
local TEXT, NAME, SOFT, OFF, RED = { 249, 249, 249, 1 }, { 230, 230, 230, 1 }, { 171, 171, 171, 1 }, { 103, 103, 103, 1 }, { 231, 88, 88, 1 }
local COLORS = { teal = TEAL, red = RED, soft = SOFT, off = OFF }

Screen.W, Screen.H = 330, 578 -- the shape of the phone's display
local W, H, SIDE = Screen.W, Screen.H, 12

-- One of our pictures, w wide. Without the picture file the app still works, in words.
local function art(d, name, x, y, w, color, share)
	local a = Art[name]
	if Screen.art == nil then return a.h / a.w * w end
	share = share or 1
	d.image(Screen.art, x, y, w * share, a.h / a.w * w, color, { a[1], a[2], a[1] + (a[3] - a[1]) * share, a[4] })
	return a.h / a.w * w
end

-- Rounded, but square when the page is laid slanting over the picture: round corners come apart there.
local function box(d, x, y, w, h, r, color)
	if Screen.square then d.rect(x, y, w, h, color) else d.round_rect(x, y, w, h, r, color) end
end

-- Text that gets smaller until it fits.
local function fit(d, text, x, y, size, face, color, align, room)
	local s = size
	while s > size * 0.55 and d.measure(text, s, face) > room do s = s - 1 end
	d.text(text, x, y + (size - s) / 2, { size = s, face = face, color = color, align = align, max_width = room })
end

local function stars(d, rating, x, y, size)
	for i = 1, 5 do
		local at, full = x + (i - 1) * (size + 4), math.max(0, math.min(1, rating - i + 1))
		art(d, "star", at, y, size, BAR)
		if full > 0.05 then art(d, "star", at, y, size, TEAL, full) end
	end
end

function Screen.splash(d)
	d.rect(0, 0, W, H, TEAL)
	art(d, "roads", 0, 0, W, { 255, 255, 255, 0.32 })
	if Screen.art ~= nil then
		art(d, "wordmark", 42, 214, 246, BLACK)
	else
		d.text("Scooter Fam", W / 2, 240, { size = 46, face = "heavy", color = BLACK, align = "center", max_width = W - 24 })
	end
end

-- c: { icon, name, line, color }
local function card(d, y, c)
	box(d, SIDE, y, W - 2 * SIDE, 66, 7, CARD)
	art(d, c.icon, SIDE + 11, y + 13, 40, COLORS[c.color] or TEAL)
	fit(d, c.name, SIDE + 64, y + 10, 23, "bold", NAME, "left", W - 2 * SIDE - 76)
	fit(d, c.line, SIDE + 64, y + 38, 17, "plain", c.color == "red" and RED or SOFT, "left", W - 2 * SIDE - 76)
	return y + 74
end

-- page: { bar, cards, big, big_color, side, message, line, stars, rows = { { text, off, icon } }, selected }
function Screen.page(d, page)
	d.rect(0, 0, W, H, BLACK)
	local y
	if page.bar ~= nil then
		d.rect(0, 0, W, 49, BAR)
		art(d, "back", 14, 15, 19, TEXT)
		art(d, "mark", W - 42, 11, 28, TEAL)
		fit(d, page.bar, W / 2, 12, 23, "bold", TEXT, "center", W - 110)
		y = 61
	else
		-- Teal with black letters, as the app's first screen. (Teal letters on black are the look of the game's Premium.)
		d.rect(0, 0, W, 150, TEAL)
		if Screen.art ~= nil then
			local a = Art.roads
			d.image(Screen.art, 0, 0, W, 150, { 255, 255, 255, 0.32 }, { a[1], a[2] + (a[4] - a[2]) * 0.04, a[3], a[2] + (a[4] - a[2]) * 0.3 })
			art(d, "wordsolid", 20, 30, 190, BLACK) -- without the fine inner line, which breaks up at this size
		else
			d.text("Scooter Fam", 20, 52, { size = 36, face = "heavy", color = BLACK })
		end
		y = 150
	end
	for _, c in ipairs(page.cards or {}) do y = card(d, y, c) end

	-- What counts now goes in the middle of what is left.
	local foot = H - 14 - #page.rows * 50
	local tall = 68 + (page.stars and 46 or 0) + (page.message and 32 or 0) + (page.line and 24 or 0)
	y = y + math.max(0, (foot - y - tall) / 2)
	if page.side ~= nil then
		local wide = d.measure(page.side, 19, "plain")
		fit(d, page.big, SIDE + 10, y, 56, "bold", COLORS[page.big_color] or TEXT, "left", W - 2 * SIDE - 32 - wide)
		d.text(page.side, W - SIDE - 10, y + 28, { size = 19, color = SOFT, align = "right" })
	else
		fit(d, page.big, W / 2, y, 60, "bold", COLORS[page.big_color] or TEXT, "center", W - 2 * SIDE)
	end
	y = y + 72
	if page.stars ~= nil then
		stars(d, page.stars, W / 2 - 93, y, 34)
		y = y + 46
	end
	if page.message ~= nil then
		fit(d, page.message, W / 2, y, 21, "bold", page.alert and RED or NAME, "center", W - 2 * SIDE)
		y = y + 29
	end
	if page.line ~= nil then fit(d, page.line, W / 2, y, 18, "plain", SOFT, "center", W - 2 * SIDE) end

	for i, r in ipairs(page.rows) do
		local at, w = foot + (i - 1) * 50, W - 2 * SIDE
		if i == page.selected then
			box(d, SIDE - 3, at, w + 6, 48, 9, TEXT)
			box(d, SIDE - 1, at + 2, w + 2, 44, 8, BLACK)
		end
		box(d, SIDE, at + 3, w, 42, 6, CARD)
		d.text(r[1], W / 2, at + 13, { size = 20, face = "bold", color = r[2] and OFF or NAME, align = "center", max_width = w - 80 })
		if r.icon ~= nil then art(d, r.icon, W - SIDE - 38, at + 11, 26, r[2] and OFF or TEAL) end
	end
end

-- What you just did, low in the middle of the picture. t: { name, points, times, run, bad }
function Screen.trick(d, t, fade)
	local x, y = d.width() / 2, d.height() * 0.74
	local function tint(c) return { c[1], c[2], c[3], fade } end
	d.text(t.name, x, y, { size = 38, face = "heavy", color = tint(t.bad and RED or TEXT), align = "center" })
	d.text(t.line, x, y + 42, { size = 26, face = "bold", color = tint(t.bad and SOFT or TEAL), align = "center" })
end

return Screen
